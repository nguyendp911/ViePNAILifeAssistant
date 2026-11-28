import XCTest
@testable import WorkflowCore
final class CoreTests: XCTestCase {
    func testPipeline() async throws {
        let result = try await Engine().run(.init(name: "Test", steps: [.init(action: .trim), .init(action: .uppercase), .init(action: .append, value: "!")]), input: "  xin chào ") { _,_,_ in throw FlowError.denied }
        XCTAssertEqual(result.output, "XIN CHÀO!"); XCTAssertEqual(result.trace.count, 3)
    }
    func testJSON() async throws {
        let result = try await Engine().run(.init(name: "JSON", steps: [.init(action: .jsonValue, value: "a")]), input: "{\"a\":42}") { _,_,_ in throw FlowError.denied }
        XCTAssertEqual(result.output, "42")
    }
    func testUnknownAction() { XCTAssertThrowsError(try AIParser.parse("{\"name\":\"X\",\"steps\":[{\"action\":\"deleteEverything\"}]}")) }
    func testHTTPS() { XCTAssertThrowsError(try Engine.safeURL("http://example.com")); XCTAssertThrowsError(try Engine.safeURL("https://user:pass@example.com")) }
    func testAI() throws { let flow = try AIParser.parse("{\"name\":\"X\",\"steps\":[{\"action\":\"uppercase\"}]}"); XCTAssertEqual(flow.steps.first?.action, .uppercase) }
    func testEffectDenied() async { do { _ = try await Engine().run(.init(name: "X", steps: [.init(action: .clipboardRead)])) { _,_,_ in throw FlowError.denied }; XCTFail() } catch { XCTAssertEqual(error.localizedDescription, FlowError.denied.localizedDescription) } }
    func testEmpty() { XCTAssertThrowsError(try Workflow(name: "X", steps: []).validate()) }
    func testBase64() async throws { let result = try await Engine().run(.init(name: "X", steps: [.init(action: .base64), .init(action: .decodeBase64)]), input: "Việt Nam") { _,_,_ in throw FlowError.denied }; XCTAssertEqual(result.output, "Việt Nam") }
}

final class PluginTests: XCTestCase {
    func testRoundTripAndExecution() async throws {
        let source = Workflow(name: "Plugin", steps: [.init(action: .trim), .init(action: .uppercase)])
        let package = try PluginPackage.decode(PluginPackage(workflow: source, author: "AI").encode())
        let installed = try package.install(into: [])
        XCTAssertEqual(installed.count, 1)
        XCTAssertEqual(installed[0].plugin?.id, source.id)
        let result = try await Engine().run(installed[0], input: "  xin chào  ") { _,_,_ in throw FlowError.denied }
        XCTAssertEqual(result.output, "XIN CHÀO")
        XCTAssertEqual(try JSONDecoder().decode([Workflow].self, from: JSONEncoder().encode(installed)), installed)
    }
    func testUpdateAndDowngrade() throws {
        var source = Workflow(name: "V1", steps: [.init(action: .count)])
        let old = PluginPackage(workflow: source)
        let installed = try old.install(into: [])
        source.name = "V2"
        let updated = try PluginPackage(workflow: source, revision: 2).install(into: installed)
        XCTAssertEqual(updated.count, 1); XCTAssertEqual(updated[0].id, installed[0].id)
        XCTAssertEqual(updated[0].plugin?.revision, 2); XCTAssertEqual(updated[0].name, "V2")
        XCTAssertThrowsError(try old.install(into: updated))
        XCTAssertEqual(PluginPackage(workflow: updated[0]).pluginID, source.id)
    }
    func testSchemaAndFormat() throws {
        let p = PluginPackage(workflow: .init(name: "Test", steps: [.init(action: .count)]))
        let raw = String(decoding: try p.encode(), as: UTF8.self)
        XCTAssertThrowsError(try PluginPackage.decode(Data(raw.replacingOccurrences(of: "\"schemaVersion\" : 1", with: "\"schemaVersion\" : 99").utf8)))
        XCTAssertThrowsError(try PluginPackage.decode(Data(raw.replacingOccurrences(of: PluginPackage.formatID, with: "other").utf8)))
        XCTAssertThrowsError(try PluginPackage.decode(Data(raw.replacingOccurrences(of: "\"count\"", with: "\"runCode\"").utf8)))
    }
    func testPermissionsAndLimits() throws {
        let p = PluginPackage(workflow: .init(name: "Test", steps: [.init(action: .clipboardRead), .init(action: .clipboardRead), .init(action: .clipboardWrite), .init(action: .showResult)]))
        XCTAssertEqual(p.permissions, [.clipboardRead, .clipboardWrite])
        XCTAssertThrowsError(try PluginPackage.decode(Data(repeating: 0, count: PluginPackage.maximumBytes + 1)))
        XCTAssertThrowsError(try PluginPackage(workflow: .init(name: "Invalid", steps: [.init(action: .httpGet, value: "http://example.com")])).encode())
    }
    func testAIImportCannotSetPluginIdentity() throws {
        let flow = Workflow(name: "X", steps: [.init(action: .count)])
        let installed = try PluginPackage(workflow: flow).install(into: [])[0]
        let parsed = try AIParser.parse(String(decoding: JSONEncoder().encode(installed), as: UTF8.self))
        XCTAssertNil(parsed.plugin); XCTAssertNotEqual(parsed.id, installed.id)
    }
    func testBundledExamples() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Plugins")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter { $0.pathExtension == "viepnplugin" }
        XCTAssertEqual(files.count, 3)
        for file in files { let package = try PluginPackage.decode(Data(contentsOf: file)); XCTAssertEqual(try package.install(into: []).count, 1) }
    }
}


final class StudioTests: XCTestCase {
    func pure(_ steps: [Step], _ input: String = "") async throws -> String {
        let result = try await Engine().run(.init(name: "Studio", steps: steps), input: input) { _,_,_ in throw FlowError.denied }
        return result.output
    }
    func testVietnameseNormalization() async throws {
        let result = try await pure([.init(action: .normalizeWhitespace), .init(action: .removeDiacritics), .init(action: .uppercase)], "  Đà   Nẵng\n")
        XCTAssertEqual(result, "DA NANG")
    }
    func testVariablesAndInterpolation() async throws {
        let result = try await pure([.init(action: .setVariable, value: "original"), .init(action: .text, value: "Xin chào"), .init(action: .append, value: " {{var:original}}")], "Việt Nam")
        XCTAssertEqual(result, "Xin chào Việt Nam")
    }
    func testBranchBothWays() async throws {
        let steps: [Step] = [.init(action: .ifContainsSkip, value: "khẩn", extra: "1"), .init(action: .prepend, value: "! "), .init(action: .showResult)]
        let yes = try await pure(steps, "Khẩn cấp"); let no = try await pure(steps, "Bình thường")
        XCTAssertEqual(yes, "! Khẩn cấp"); XCTAssertEqual(no, "Bình thường")
    }
    func testJSONAndNumbers() async throws {
        let value = try await pure([.init(action: .jsonPath, value: "items.0.price"), .init(action: .multiplyNumber, value: "2"), .init(action: .roundNumber, value: "2")], "{\"items\":[{\"price\":12.345}]}")
        XCTAssertEqual(Double(value), 24.69)
    }
    func testBadBranchAndVariable() {
        XCTAssertThrowsError(try Workflow(name: "Bad", steps: [.init(action: .ifEqualsSkip, value: "x", extra: "1")]).validate())
        XCTAssertThrowsError(try Workflow(name: "Bad", steps: [.init(action: .setVariable, value: "x y")]).validate())
        XCTAssertThrowsError(try Workflow(name: "Bad", steps: [.init(action: .repeatText, value: "101")]).validate())
    }
    func testSimulationBlocksEffects() async {
        do { _ = try await WorkflowDiagnostics.simulate(.init(name: "Blocked", steps: [.init(action: .clipboardRead)]), input: ""); XCTFail("External effect should be blocked") }
        catch { XCTAssertTrue(error.localizedDescription.contains("Mô phỏng dừng")) }
    }
    func testEncodedURL() async throws {
        let value = try await pure([.init(action: .urlEncode), .init(action: .urlDecode)], "Việt Nam? &")
        XCTAssertEqual(value, "Việt Nam? &")
    }
    func testRepeatBound() async {
        do { _ = try await pure([.init(action: .repeatText, value: "100")], String(repeating: "x", count: 20_000)); XCTFail() }
        catch { XCTAssertTrue(error.localizedDescription.contains("giới hạn")) }
    }
    func testMissingVariableWarning() {
        XCTAssertFalse(WorkflowDiagnostics.warnings(.init(name: "Warn", steps: [.init(action: .getVariable, value: "missing")])).isEmpty)
    }
    func testVariableNotRecursive() async throws {
        let value = try await pure([.init(action: .setVariable, value: "a"), .init(action: .text, value: "{{var:a}}")], "{{input}}")
        XCTAssertEqual(value, "{{input}}")
    }
}


final class PluginStudio4Tests: XCTestCase {
    func testFormRoundTripAndInput() throws {
        var flow = Workflow(name:"Form",steps:[.init(action:.jsonPath,value:"message")])
        flow.form = PluginForm(title:"Input",fields:[.init(key:"message",label:"Message",kind:.text,required:true),.init(key:"enabled",label:"Enabled",kind:.toggle)])
        let p = PluginPackage(workflow:flow)
        XCTAssertEqual(p.schemaVersion,2)
        let decoded = try PluginPackage.decode(p.encode())
        let input = try XCTUnwrap(decoded.workflow.form).encodeInput(["message":"hello","enabled":"true"])
        XCTAssertEqual(try JSONDecoder().decode([String:String].self,from:Data(input.utf8))["message"],"hello")
        XCTAssertThrowsError(try decoded.workflow.form?.encodeInput(["message":"","enabled":"true"]))
    }
    func testDuplicateFormKeys() {
        let f = PluginForm(title:"Input",fields:[.init(key:"a",label:"A"),.init(key:"a",label:"B")])
        XCTAssertThrowsError(try f.validate())
    }
    func testSchemaOneRejectsForm() throws {
        var flow = Workflow(name:"Form",steps:[.init(action:.showResult)])
        flow.form = .init(title:"Input",fields:[.init(key:"a",label:"A")])
        let data = try PluginPackage(workflow:flow).encode()
        var obj = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any]); obj["schemaVersion"] = 1
        XCTAssertThrowsError(try PluginPackage.decode(JSONSerialization.data(withJSONObject:obj)))
    }
    func testIfElse() async throws {
        let flow = Workflow(name:"If",steps:[.init(action:.ifEqualsSkip,value:"yes",extra:"2"),.init(action:.text,value:"Y"),.init(action:.jumpForward,value:"1"),.init(action:.text,value:"N"),.init(action:.showResult)])
        let yes = try await WorkflowDiagnostics.simulate(flow,input:"yes")
        let no = try await WorkflowDiagnostics.simulate(flow,input:"no")
        XCTAssertEqual(yes.output,"Y"); XCTAssertEqual(no.output,"N")
    }
    func testMapLines() async throws {
        let flow = Workflow(name:"Map",steps:[.init(action:.mapLines,value:"trim"),.init(action:.mapLines,value:"removeEmpty")])
        let result = try await WorkflowDiagnostics.simulate(flow,input:" A \n \n B ")
        XCTAssertEqual(result.output,"A\nB")
    }
    func testOptimizer() throws {
        let flow = Workflow(name:"Opt",steps:[.init(action:.trim),.init(action:.trim),.init(action:.uppercase)])
        XCTAssertEqual(try WorkflowOptimizer.proposal(flow).steps.count,2)
        let branch = Workflow(name:"Branch",steps:[.init(action:.ifEqualsSkip,value:"x",extra:"1"),.init(action:.trim),.init(action:.trim)])
        XCTAssertEqual(try WorkflowOptimizer.proposal(branch).steps.count,3)
    }
    func testVideoRangeTransport() async throws {
        let flow = Workflow(name:"Video",steps:[.init(action:.videoTrim,value:"1",extra:"3")])
        let result = try await Engine().run(flow) { action,value,_ in
            XCTAssertEqual(action,.videoTrim)
            XCTAssertEqual(try JSONDecoder().decode([String].self,from:Data(value.utf8)),["1","3"])
            return "done"
        }
        XCTAssertEqual(result.output,"done")
    }
    func testMediaSimulationBlocked() async {
        do { _ = try await WorkflowDiagnostics.simulate(.init(name:"OCR",steps:[.init(action:.photoOCR)]),input:""); XCTFail("Should stop before photo access") }
        catch { XCTAssertTrue(error.localizedDescription.contains("Mô phỏng dừng")) }
    }
    func testPluginCallRejectsInvalidID() {
        XCTAssertThrowsError(try Workflow(name:"Call",steps:[.init(action:.callPlugin,value:"invalid")]).validate())
    }
    func testSDKExamples() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let examples = try FileManager.default.contentsOfDirectory(at:root.appendingPathComponent("SDK/examples"),includingPropertiesForKeys:nil).filter{$0.pathExtension=="viepnplugin"}
        XCTAssertGreaterThanOrEqual(examples.count,6)
        for url in examples { _ = try PluginPackage.decode(Data(contentsOf:url)) }
    }
}


final class MiniAppTests: XCTestCase {
    func testDatabaseRoundTrip() throws {
        var db = PluginDatabase()
        try db.append(collection:"expenses",input:"{\"amount\":\"12000\",\"note\":\"Cà phê\"}")
        try db.append(collection:"expenses",input:"{\"amount\":\"3000\"}")
        XCTAssertEqual(db.records("expenses").count,2)
        XCTAssertEqual(try db.sum(collection:"expenses",field:"amount"),15000)
        XCTAssertEqual(try JSONDecoder().decode(PluginDatabase.self,from:JSONEncoder().encode(db)),db)
        XCTAssertEqual(try JSONDecoder().decode([String:String].self,from:Data(db.latest("expenses").utf8))["amount"],"3000")
    }
    func testDatabaseIsolationAndRemove() throws {
        var first = PluginDatabase(); let second = PluginDatabase()
        try first.append(collection:"notes",input:"{\"note\":\"hello\"}")
        XCTAssertTrue(second.records("notes").isEmpty)
        let id = try XCTUnwrap(first.records("notes").first?.id)
        first.remove(collection:"notes",id:id); XCTAssertTrue(first.collections.isEmpty)
    }
    func testDatabaseRejectsBadData() throws {
        var db = PluginDatabase()
        XCTAssertThrowsError(try db.append(collection:"../bad",input:"{\"x\":\"ok\"}"))
        XCTAssertThrowsError(try db.append(collection:"notes",input:"{\"x\":1}"))
        XCTAssertThrowsError(try db.append(collection:"notes",input:"{}"))
        XCTAssertThrowsError(try db.append(collection:"notes",input:"{\"bad key\":\"x\"}"))
        XCTAssertTrue(db.collections.isEmpty)
        try db.append(collection:"notes",input:"{\"amount\":\"NaN\"}")
        XCTAssertThrowsError(try db.sum(collection:"notes",field:"amount"))
    }
    func testDatabaseLimits() throws {
        var db = PluginDatabase()
        for i in 0..<16 { try db.append(collection:"c\(i)",input:"{\"x\":\"a\"}") }
        XCTAssertThrowsError(try db.append(collection:"overflow",input:"{\"x\":\"b\"}"))
        XCTAssertEqual(db.collections.count,16)
    }
    func testSchema3AndDowngrade() throws {
        var flow = Workflow(name:"App",steps:[.init(action:.dbAppend,value:"notes")])
        flow.appearance = .init(theme:.jade,icon:.notebook,dashboard:.init(collection:"notes"))
        let package = PluginPackage(workflow:flow)
        XCTAssertEqual(package.schemaVersion,3)
        let decoded = try PluginPackage.decode(package.encode())
        XCTAssertEqual(decoded.workflow.appearance,flow.appearance)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with:package.encode()) as? [String:Any])
        json["schemaVersion"] = 2
        XCTAssertThrowsError(try PluginPackage.decode(JSONSerialization.data(withJSONObject:json)))
    }
    func testDatabaseEffectTransport() async throws {
        let flow = Workflow(name:"Sum",steps:[.init(action:.dbSum,value:"expenses",extra:"amount")])
        let result = try await Engine().run(flow) { action,value,_ in
            XCTAssertEqual(action,.dbSum)
            XCTAssertEqual(try JSONDecoder().decode([String].self,from:Data(value.utf8)),["expenses","amount"])
            return "42"
        }
        XCTAssertEqual(result.output,"42")
    }
    func testDatabaseSimulationBlocked() async {
        do { _ = try await WorkflowDiagnostics.simulate(.init(name:"DB",steps:[.init(action:.dbList,value:"notes")]),input:""); XCTFail("Should not read data") }
        catch { XCTAssertTrue(error.localizedDescription.contains("Mô phỏng dừng")) }
    }
    func testMiniAppExamples() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let urls = try FileManager.default.contentsOfDirectory(at:root.appendingPathComponent("SDK/examples"),includingPropertiesForKeys:nil).filter{$0.lastPathComponent.hasSuffix("-miniapp.viepnplugin")}
        XCTAssertEqual(urls.count,5)
        for url in urls { let p = try PluginPackage.decode(Data(contentsOf:url)); XCTAssertEqual(p.schemaVersion,3) }
    }
    func testInvalidDashboard() {
        XCTAssertThrowsError(try PluginAppearance(theme:.ocean,icon:.chart,dashboard:.init(collection:"../bad")).validate())
    }
    func testDatabaseNeedsSchema3() throws {
        let flow = Workflow(name:"Data",steps:[.init(action:.dbCount,value:"notes")])
        XCTAssertEqual(PluginPackage(workflow:flow).schemaVersion,3)
        XCTAssertThrowsError(try Workflow(name:"Bad",steps:[.init(action:.dbSum,value:"notes",extra:"bad key")]).validate())
    }
}


final class HomeScreenLaunchTests: XCTestCase {
    func testLinkRoundTrip() throws {
        let id = UUID()
        let url = WorkflowLaunchLink.url(for: id)
        XCTAssertEqual(url.scheme, "viepnshortcuts")
        XCTAssertEqual(try WorkflowLaunchLink.identifier(from: url), id)
    }
    func testRejectUntrustedRoutes() {
        let id = UUID().uuidString
        for text in ["https://open/\(id)", "viepnshortcuts://run/\(id)", "viepnshortcuts://open/\(id)?run=true", "viepnshortcuts://open/\(id)#fragment", "viepnshortcuts://open/\(id)/more", "viepnshortcuts://user@open/\(id)", "viepnshortcuts://open:80/\(id)", "viepnshortcuts://open/not-a-uuid"] {
            XCTAssertThrowsError(try WorkflowLaunchLink.identifier(from: URL(string: text)!))
        }
    }
    func testStableAfterRenameAndUpdate() throws {
        let workflow = Workflow(name:"Before",steps:[.init(action:.showResult)])
        let link = WorkflowLaunchLink.url(for: workflow.id)
        var updated = workflow; updated.name = "After"
        XCTAssertEqual(try WorkflowLaunchLink.resolve(WorkflowLaunchLink.identifier(from:link),in:[updated]).name,"After")
    }
    func testMissingAndDuplicateID() throws {
        let workflow = Workflow(name:"Plugin",steps:[.init(action:.showResult)])
        XCTAssertThrowsError(try WorkflowLaunchLink.resolve(workflow.id,in:[]))
        XCTAssertThrowsError(try WorkflowLaunchLink.resolve(workflow.id,in:[workflow,workflow]))
    }
}


final class NotificationAutomationTests: XCTestCase {
    let amountPattern = #"(?i)\+[ \t]{0,2}([0-9]{1,3}[.,][0-9]{3}[.,][0-9]{3}|[0-9]{1,3}[.,][0-9]{3}|[0-9]{1,12})[ \t]{0,3}(?:VND|VNĐ|đ)"#
    func makeFlow() -> Workflow {
        Workflow(name:"Bank",steps:[.init(action:.notificationReceived),.init(action:.notificationBody),.init(action:.regexMatch,value:amountPattern,extra:"1"),.init(action:.regexReplace,value:"[.,]"),.init(action:.prepend,value:"Bạn vừa nhận "),.init(action:.append,value:" đồng")])
    }
    func testAmountAndBalance() async throws {
        let result = try await NotificationAutomation.process(makeFlow(),body:"TK 1234 +1.250.000 VND; SD 9.000.000 VND")
        XCTAssertEqual(result,"Bạn vừa nhận 1250000 đồng")
    }
    func testCommaAmount() async throws {
        let result = try await NotificationAutomation.process(makeFlow(),body:"+ 25,000 VND")
        XCTAssertEqual(result,"Bạn vừa nhận 25000 đồng")
    }
    func testNoMatchOrAmbiguous() async {
        for body in ["OTP 123456", "SD 1.000.000 VND", "+100 VND +200 VND", "-100 VND"] {
            do { _ = try await NotificationAutomation.process(makeFlow(),body:body); XCTFail("Should not match") } catch {}
        }
    }
    func testOriginalBodyRestored() async throws {
        let flow = Workflow(name:"Restore",steps:[.init(action:.text,value:"changed"),.init(action:.notificationBody)])
        let result = try await NotificationAutomation.process(flow,body:"original")
        XCTAssertEqual(result,"original")
    }
    func testMissingNotificationContext() async {
        do { _ = try await Engine().run(makeFlow(),input:"sample") { _,_,_ in throw FlowError.denied }; XCTFail("Missing context") } catch {}
    }
    func testUnsafeRegexRejected() {
        for pattern in ["(a+)+", "(a){1,4}", "a*", "(?=a)", #"\1"#, "a{0,64}a{0,64}"] { XCTAssertThrowsError(try SafeRegex.compile(pattern)) }
    }
    func testLiteralReplacement() throws {
        XCTAssertEqual(try SafeRegex.replace("[0-9]",in:"1",with:"$1"),"$1")
    }
    func testSpeechAndNetworkBlockedInAutomation() async {
        for action in [Action.speakText,.httpGet,.dbAppend,.aiText] {
            let flow = Workflow(name:"Blocked",steps:[.init(action:.notificationBody),.init(action:action)])
            do { _ = try await NotificationAutomation.process(flow,body:"x"); XCTFail("Effects not allowed") } catch {}
        }
    }
    func testSpeakNeedsApproval() { XCTAssertTrue(Action.speakText.needsApproval) }
}


final class HomeScreenProfileTests: XCTestCase {
    private let png = Data(base64Encoded:"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jC2sAAAAASUVORK5CYII=")!
    func testProfileOnlyContainsRemovableClips() throws {
        let id = UUID()
        let data = try HomeScreenProfile.encode([.init(workflowID:id,label:"Chi tiêu & Nhật ký",iconPNG:png)])
        let obj = try XCTUnwrap(PropertyListSerialization.propertyList(from:data,options:[],format:nil) as? [String:Any])
        XCTAssertEqual(obj["PayloadType"] as? String,"Configuration")
        XCTAssertEqual(obj["PayloadRemovalDisallowed"] as? Bool,false)
        let payloads = try XCTUnwrap(obj["PayloadContent"] as? [[String:Any]])
        XCTAssertEqual(payloads.count,1)
        let clip = try XCTUnwrap(payloads.first)
        XCTAssertEqual(clip["PayloadType"] as? String,"com.apple.webClip.managed")
        XCTAssertEqual(clip["Label"] as? String,"Chi tiêu & Nhật ký")
        XCTAssertEqual(clip["IsRemovable"] as? Bool,true)
        XCTAssertEqual(clip["Icon"] as? Data,png)
        XCTAssertNil(clip["TargetApplicationBundleIdentifier"])
        let url = try XCTUnwrap(URL(string:try XCTUnwrap(clip["URL"] as? String)))
        XCTAssertEqual(try WorkflowLaunchLink.identifier(from:url),id)
    }
    func testBatchUniquePayloads() throws {
        let clips = (0..<3).map { HomeScreenClip(workflowID:UUID(),label:"Plugin \($0)",iconPNG:png) }
        let data = try HomeScreenProfile.encode(clips)
        let obj = try XCTUnwrap(PropertyListSerialization.propertyList(from:data,options:[],format:nil) as? [String:Any])
        let payloads = try XCTUnwrap(obj["PayloadContent"] as? [[String:Any]])
        XCTAssertEqual(Set(payloads.compactMap { $0["PayloadUUID"] as? String }).count,3)
        XCTAssertEqual(payloads.compactMap { $0["URL"] as? String },clips.map { WorkflowLaunchLink.url(for:$0.workflowID).absoluteString })
    }
    func testInvalidProfiles() {
        let id = UUID()
        XCTAssertThrowsError(try HomeScreenProfile.encode([]))
        XCTAssertThrowsError(try HomeScreenProfile.encode([.init(workflowID:id,label:" ",iconPNG:png)]))
        XCTAssertThrowsError(try HomeScreenProfile.encode([.init(workflowID:id,label:"A",iconPNG:Data("bad".utf8))]))
        let clip = HomeScreenClip(workflowID:id,label:"A",iconPNG:png)
        XCTAssertThrowsError(try HomeScreenProfile.encode([clip,clip]))
        XCTAssertThrowsError(try HomeScreenProfile.encode((0..<21).map { HomeScreenClip(workflowID:UUID(),label:"P \($0)",iconPNG:png) }))
    }
}
