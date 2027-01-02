import AppKit
import IOKit
import IOKit.ps
import SystemConfiguration
typealias Dict = [String:Any]
enum State:Int,CaseIterable {
 case ok, warning, off
 var title:String { ["检查通过","代理异常","Clash 未运行"][rawValue] }
}

// All marks are holes in a single white silhouette. A transparency group keeps
// those holes local to this drawing when it is composited onto the menu bar.
func cat(_ state: State, _ size: CGFloat = 22) -> NSImage {
 let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { _ in
  guard let g = NSGraphicsContext.current?.cgContext else { return false }
  g.saveGState()
  g.scaleBy(x: size / 22, y: size / 22)
  g.beginTransparencyLayer(auxiliaryInfo: nil)
  g.setFillColor(NSColor.white.cgColor)
  g.setStrokeColor(NSColor.white.cgColor)
  g.setLineCap(.round)
  g.setLineJoin(.round)
  func move(_ x: CGFloat, _ y: CGFloat) { g.move(to: CGPoint(x: x, y: y)) }
  func line(_ x: CGFloat, _ y: CGFloat) { g.addLine(to: CGPoint(x: x, y: y)) }
  func curve(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ x: CGFloat, _ y: CGFloat) {
   g.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
  }
  func stroke(_ width: CGFloat) {
   g.setLineWidth(width)
   g.strokePath()
  }

  // Rounded ear tips, full cheeks, and a shallow curve across the crown.
  move(1.65, 9.0)
  curve(1.2, 6.0, 1.45, 1.75, 2.9, 1.75)
  curve(4.3, 1.75, 6.35, 3.35, 7.75, 4.7)
  curve(9.7, 4.25, 12.3, 4.25, 14.25, 4.7)
  curve(15.65, 3.35, 17.7, 1.75, 19.1, 1.75)
  curve(20.55, 1.75, 20.8, 6.0, 20.35, 9.0)
  curve(23.65, 16.2, 18.75, 20.2, 11.0, 20.2)
  curve(3.25, 20.2, -1.65, 16.2, 1.65, 9.0)
  g.closePath()
  g.fillPath()
  g.setBlendMode(.destinationOut)

  for side: CGFloat in [1, -1] {
   g.saveGState()
   if side < 0 {
    g.translateBy(x: 22, y: 0)
    g.scaleBy(x: -1, y: 1)
   }
   move(3.35, 7.45)
   curve(3.0, 7.0, 3.1, 4.05, 3.65, 4.05)
   curve(4.1, 4.05, 5.55, 5.2, 5.85, 5.65)
   curve(4.95, 6.05, 4.15, 6.6, 3.35, 7.45)
   g.fillPath()
   g.restoreGState()
  }

  for x: CGFloat in [6.5, 15.5] {
   switch state {
   case .ok:
    move(x - 2.05, 11.6)
    curve(x - 1.25, 9.1, x + 1.25, 9.1, x + 2.05, 11.6)
    stroke(1.8)
   case .warning:
    move(x - 2.05, 9.55)
    curve(x - 1.7, 7.15, x + 2.1, 7.25, x + 2.1, 9.45)
    curve(x + 2.1, 10.9, x, 10.85, x, 12.1)
    stroke(1.55)
    g.fillEllipse(in: CGRect(x: x - 0.95, y: 13.55, width: 1.9, height: 1.9))
   case .off:
    move(x - 1.85, 9.2); line(x + 1.85, 12.9)
    move(x + 1.85, 9.2); line(x - 1.85, 12.9)
    stroke(1.7)
   }
  }
  switch state {
  case .ok:
   move(8.05, 14.3)
   curve(8.5, 15.95, 10.3, 15.85, 11, 14.55)
   curve(11.7, 15.85, 13.5, 15.95, 13.95, 14.3)
   stroke(1.45)
  case .warning:
   g.fillEllipse(in: CGRect(x: 9.85, y: 14.15, width: 2.3, height: 2.65))
  case .off:
   move(9.1, 16.05)
   curve(10.2, 14.85, 11.8, 14.85, 12.9, 16.05)
   stroke(1.5)
  }
  g.endTransparencyLayer()
  g.restoreGState()
  return true
 }
 image.isTemplate = false
 return image
}
func run(_ args:[String])->String? {
 let task=Process(),pipe=Pipe();task.executableURL=URL(fileURLWithPath:args[0]);task.arguments=Array(args.dropFirst())
 task.standardOutput=pipe;task.standardError=FileHandle.nullDevice
 task.environment=["PATH":"/usr/bin:/bin:/usr/sbin:/sbin"]
 do {try task.run()} catch {return nil}
 let data=pipe.fileHandleForReading.readDataToEndOfFile();task.waitUntilExit()
 return task.terminationStatus==0 ? String(data:data,encoding:.utf8) : nil
}
func api(_ path:String)->Dict? {
 let socket="/var/run/clash-verge-service/users/\(getuid())/verge-mihomo.sock"
 guard let s=run(["/usr/bin/curl","-q","-fs","--max-time","2" ,"--noproxy","*","--unix-socket",socket,"http://localhost/"+path]) else {return nil}
 return (try? JSONSerialization.jsonObject(with:Data(s.utf8))) as? Dict
}
struct Report {
 var state:State
 var reason:String
 var detail:String=""
 var stamp:Date?=nil
}
func inspect(_ previous:Report?,_ force:Bool)->Report {
 guard let c=api("configs") else {
 let active=run(["/usr/bin/pgrep","-x","clash-verge|verge-mihomo"]) != nil
 return active ? Report(state:.warning,reason:"无法读取 Clash 核心状态") : Report(state:.off,reason:"没有检测到 Clash 或代理核心")
 }
 guard (c["tun"] as? Dict)?["enable"] as? Bool == true else{return Report(state:.warning,reason:"TUN 未开启")}
 guard let port=c["mixed-port"] as? Int,(1...65535).contains(port),let proxies=SCDynamicStoreCopyProxies(nil) as? Dict,proxies["HTTPSEnable"] as? Int == 1, ["127.0.0.1","localhost"].contains(proxies["HTTPSProxy"] as? String ?? ""),proxies["HTTPSPort"] as? Int==port else{return Report(state:.warning,reason:"系统 HTTPS 代理与原设置不符")}
 guard c["mode"] as? String=="rule" else{return Report(state:.warning,reason:"Clash 已离开规则模式")}
 let prefs=UserDefaults.standard
 let name=prefs.string(forKey:"Selector") ?? ""
 let expected=prefs.string(forKey:"ExpectedNode") ?? ""
 let region=prefs.string(forKey:"ExitRegion") ?? ""
 if !name.isEmpty {
  let allowed=CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn:"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"))
  guard let escaped=name.addingPercentEncoding(withAllowedCharacters:allowed),
        let group=api("proxies/"+escaped),let node=group["now"] as? String
  else{return Report(state:.warning,reason:"无法读取指定的策略组")}
  if !expected.isEmpty && node != expected{return Report(state:.warning,reason:"当前节点与预期不符")}
 }
 let detail="TUN 已开启  ·  规则模式  ·  端口 \(port)"
 if region.isEmpty {return Report(state:.ok,reason:"本机代理设置正常，未检查出口",detail:detail)}
 if !force,let old=previous,old.detail==detail,let stamp=old.stamp,Date().timeIntervalSince(stamp) < (old.state == .ok ? 90 : 20),Date()>=stamp {return old}
 let trace=run(["/usr/bin/curl","-q","-fs","--max-time","6","--noproxy","","--proxy","http://127.0.0.1:\(port)","https://www.cloudflare.com/cdn-cgi/trace"])
 guard let loc=trace?.split(separator:"\n").first(where:{$0.hasPrefix("loc=")})?.dropFirst(4),loc.count==2 else{return Report(state:.warning,reason:"暂时无法验证代理出口",detail:detail,stamp:Date())}
 return loc==region ? Report(state:.ok,reason:"出口地区已验证为 "+region,detail:detail,stamp:Date()) : Report(state:.warning,reason:"出口地区为 "+loc,detail:detail,stamp:Date())
}
struct MacBattery {
 let percent: Int
 let power: String
 let cycles: Int?
 var label: String { "电量  \(percent)%  ·  \(power)" }
 func healthLabel(_ health: Int?) -> String {
  [cycles.map { "循环 \($0) 次" }, health.map { "电池健康度 \($0)%" }]
   .compactMap { $0 }.joined(separator:"  ·  ")
 }
 // IOPS Max Capacity is the charge scale, not the health percentage.
 static func maximumCapacity(in data: Data) -> Int? {
  guard let report = try? JSONSerialization.jsonObject(with:data) as? [String:[Dict]],
        let records = report["SPPowerDataType"] else { return nil }
  for record in records {
   guard let info = record["sppower_battery_health_info"] as? Dict,
         let value = info["sppower_battery_health_maximum_capacity"] else { continue }
   let raw = String(describing:value).trimmingCharacters(in:.whitespacesAndNewlines)
   let digits = raw.hasSuffix("%") ? String(raw.dropLast()) : raw
   if let number = Int(digits.trimmingCharacters(in:.whitespaces)), (0...100).contains(number) {
    return number
   }
  }
  return nil
 }
 static func readHealth() -> Int? {
  let process = Process(), output = Pipe()
  process.executableURL = URL(fileURLWithPath:"/usr/sbin/system_profiler")
  process.arguments = ["SPPowerDataType","-json","-timeout","12"]
  process.standardOutput = output
  process.standardError = FileHandle.nullDevice
  do { try process.run() } catch { return nil }
  let data = output.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  return process.terminationStatus == 0 ? maximumCapacity(in:data) : nil
 }
 private static func readCycles() -> Int? {
  let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
  guard service != IO_OBJECT_NULL else { return nil }
  defer { IOObjectRelease(service) }
  guard let count = IORegistryEntryCreateCFProperty(service, "CycleCount" as CFString, nil, 0)?
    .takeRetainedValue() as? Int, count >= 0 else { return nil }
  return count
 }
 init?(_ source: Dict) {
  guard source[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
        source[kIOPSIsPresentKey] as? Bool != false,
        let current = source[kIOPSCurrentCapacityKey] as? Int,
        let full = source[kIOPSMaxCapacityKey] as? Int,
        full > 0, current >= 0 else { return nil }
  percent = Int(min(100, Double(current) / Double(full) * 100).rounded())
  cycles = Self.readCycles()
  if source[kIOPSIsChargingKey] as? Bool == true { power = "正在充电" }
  else if source[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue {
   power = percent == 100 ? "已充满" : "已接电源，未充电"
  } else { power = "使用电池" }
 }
 static func read() -> MacBattery? {
  guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
        let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
  for source in sources {
   if let data = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? Dict,
      let battery = MacBattery(data) { return battery }
  }
  return nil
 }
}

func statusIcon(_ state: State, _ percent: Int?) -> NSImage {
 guard let percent else { return cat(state, 17) }
 let face = cat(state, 15)
 let image = NSImage(size:NSSize(width:22,height:22),flipped:false){ _ in
  // Lower the ears a little so the gap to the ring matches the cheeks.
  face.draw(in:NSRect(x:3.5,y:2.75,width:15,height:15))
  guard let g=NSGraphicsContext.current?.cgContext else {return false}
  g.saveGState()
  defer {g.restoreGState()}
  g.setLineWidth(1.5)
  g.setLineCap(.round)
  g.setStrokeColor(NSColor.white.withAlphaComponent(0.28).cgColor)
  let track = CGRect(x:1.25,y:1.25,width:19.5,height:19.5)
  g.strokeEllipse(in:track)
  g.setStrokeColor(NSColor.white.cgColor)
  if percent >= 100 {g.strokeEllipse(in:track)}
  else if percent > 0 {
   let start = CGFloat.pi/2
   g.addArc(center:CGPoint(x:track.midX,y:track.midY),radius:track.width/2,startAngle:start,
            endAngle:start-2*CGFloat.pi*CGFloat(percent)/100,clockwise:true)
   g.strokePath()
  }
  return true
 }
 image.isTemplate=false
 return image
}

final class CatApp: NSObject, NSApplicationDelegate {
 let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
 let batteryRow = NSMenuItem(), healthRow = NSMenuItem()
 var batteryInfo: MacBattery?
 var health: Int?
 var healthPending = false
 var nextHealthRead = Date.distantPast
 var powerSource: CFRunLoopSource?
 let menu=NSMenu(), heading=NSMenuItem(), reason=NSMenuItem(), detail=NSMenuItem(), stamp=NSMenuItem()
 var last: Report?, busy=false, again=false
 var visibleState: State?
 var batteryPercent: Int?

 func applicationDidFinishLaunching(_ notification:Notification) {
  if NSRunningApplication.runningApplications(withBundleIdentifier:"local.community.ClashCat").count>1 {NSApp.terminate(nil);return}
  for row in [heading,reason,detail,stamp,batteryRow,healthRow] {menu.addItem(row)}
  menu.addItem(.separator())
  func action(_ title:String,_ sel:Selector) {
   let entry=menu.addItem(withTitle:title,action:sel,keyEquivalent:"");entry.target=self
  }
  action("立即检测",#selector(refresh))
  action("检查设置…",#selector(configure))
  action("打开 Clash Verge",#selector(openClash))
  menu.addItem(.separator());action("退出守网猫",#selector(quit))
  item.menu=menu
  item.button?.title = ""
  item.button?.imagePosition = .imageOnly
  item.button?.imageScaling = .scaleProportionallyDown
  powerSource = IOPSNotificationCreateRunLoopSource({ context in
   guard let context else { return }
   Unmanaged<CatApp>.fromOpaque(context).takeUnretainedValue().updateBattery()
  }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
  if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .commonModes) }
  updateBattery()
  display(Report(state:.warning,reason:"正在检测…"))
  NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(refresh),name:NSWorkspace.didWakeNotification,object:nil)
  refresh()
  let timer=Timer(timeInterval:5,repeats:true){[weak self] _ in self?.update(false)}
  timer.tolerance=0.6;RunLoop.main.add(timer,forMode:.common)
 }
 func applicationWillTerminate(_ notification:Notification) {
  if let powerSource { CFRunLoopSourceInvalidate(powerSource) }
 }
 func updateBattery() {
  let battery = MacBattery.read()
  let cycleChanged = batteryInfo?.cycles != battery?.cycles
  batteryInfo = battery
  if batteryPercent != battery?.percent {
   batteryPercent = battery?.percent
   if let visibleState {item.button?.image=statusIcon(visibleState,batteryPercent)}
  }
  batteryRow.title = battery?.label ?? ""
  batteryRow.isHidden = battery == nil
  if battery == nil { health = nil; nextHealthRead = .distantPast }
  updateHealthRow()
  guard battery != nil, !healthPending, cycleChanged || Date() >= nextHealthRead else { return }
  healthPending = true
  DispatchQueue.global(qos:.utility).async { [weak self] in
   let result = MacBattery.readHealth()
   DispatchQueue.main.async { [weak self] in
    guard let self else { return }
    self.healthPending = false
    guard self.batteryInfo != nil else { return }
    self.health = result
    self.nextHealthRead = Date().addingTimeInterval(result == nil ? 900 : 21600)
    self.updateHealthRow()
   }
  }
 }
 func updateHealthRow() {
  healthRow.title = batteryInfo?.healthLabel(health) ?? ""
  healthRow.isHidden = healthRow.title.isEmpty
  updateDescription()
 }
 func display(_ r:Report) {
  if visibleState != r.state {
   item.button?.image=statusIcon(r.state,batteryPercent)
   let menuImage=cat(r.state,18)
   menuImage.isTemplate=true
   heading.image=menuImage
   visibleState=r.state
  }
  heading.title="守网猫   ·   "+r.state.title
  reason.title=r.reason;detail.title=r.detail;detail.isHidden=r.detail.isEmpty
  stamp.title="出口检测  "+(r.stamp.map{DateFormatter.localizedString(from:$0,dateStyle:.none,timeStyle:.medium)} ?? "—")
  updateDescription()
 }
 func updateDescription() {
  let description=[heading.title,reason.title,batteryRow.title,healthRow.title].filter { !$0.isEmpty }.joined(separator:"\n")
  item.button?.toolTip=description
  item.button?.setAccessibilityLabel(description)
 }
 func update(_ force:Bool) {
  if busy {again=again || force;return}
  busy=true;let old=last
  DispatchQueue.global(qos:.utility).async {
   let r=inspect(old,force)
   DispatchQueue.main.async {
    self.busy=false;self.last=r;self.display(r)
    if self.again {self.again=false;self.update(true)}
   }
  }
 }
 @objc func configure(){
  NSApp.activate(ignoringOtherApps:true)
  let prefs=UserDefaults.standard
  let prompt=NSAlert()
  prompt.messageText="守网猫 · 检查设置"
  prompt.informativeText="留空仅检查本机代理。填入两位地区代码后，会定期通过代理访问 Cloudflare 验证出口。指定节点时需同时填写策略组。"
  let form=NSView(frame:NSRect(x:0,y:0,width:310,height:114))
  let names=["Selector","ExpectedNode","ExitRegion"]
  var fields=[NSTextField]()
  for (i,title) in ["策略组","期望节点","出口地区"].enumerated(){
   let y=CGFloat(78-36*i)
   let label=NSTextField(labelWithString:title)
   label.frame=NSRect(x:0,y:y+3,width:76,height:23)
   let field=NSTextField(frame:NSRect(x:80,y:y,width:220,height:26))
   field.stringValue=prefs.string(forKey:names[i]) ?? ""
   field.placeholderString=["可选，填写完整组名","可选，填写完整节点名","可选，两位字母"][i]
   form.addSubview(label);form.addSubview(field);fields.append(field)
  }
  prompt.accessoryView=form
  prompt.addButton(withTitle:"保存");prompt.addButton(withTitle:"取消")
  prompt.window.initialFirstResponder=fields.first
  while prompt.runModal() == .alertFirstButtonReturn {
   var values=fields.map{$0.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)}
   values[2]=values[2].uppercased()
   if values[0].isEmpty && !values[1].isEmpty { prompt.messageText="请填写节点所属的策略组";continue }
   if !values[2].isEmpty && values[2].range(of:"^[A-Z]{2}$",options:.regularExpression)==nil { prompt.messageText="出口地区请输入两位字母";continue }
   for i in names.indices {prefs.set(values[i],forKey:names[i])}
   last=nil;refresh();break
  }
 }
 @objc func refresh(){updateBattery();update(true)}
 @objc func openClash(){NSWorkspace.shared.open(URL(fileURLWithPath:"/Applications/Clash Verge.app"))}
 @objc func quit(){NSApp.terminate(nil)}
}

func png(_ image: NSImage, _ width: Int) throws -> Data {
 let height = Int((CGFloat(width) * image.size.height / image.size.width).rounded())
 guard let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:width, pixelsHigh:height,
        bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
        bytesPerRow:0,bitsPerPixel:0) else { throw CocoaError(.fileWriteUnknown) }
 bitmap.size=image.size
 guard let context = NSGraphicsContext(bitmapImageRep:bitmap) else { throw CocoaError(.fileWriteUnknown) }
 NSGraphicsContext.saveGraphicsState()
 NSGraphicsContext.current=context
 image.draw(in:NSRect(origin:.zero,size:image.size))
 NSGraphicsContext.restoreGraphicsState()
 guard let data=bitmap.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
 return data
}

func preview() -> NSImage {
 NSImage(size:NSSize(width:456,height:158),flipped:false){ rect in
  NSColor(white:0.115,alpha:1).setFill()
  NSBezierPath(roundedRect:rect,xRadius:20,yRadius:20).fill()
  let names=["连接正常", "代理异常", "未运行"]
  for state in State.allCases {
   let center=CGFloat(state.rawValue*152+76)
   let icon = statusIcon(state,[80,45,15][state.rawValue])
   icon.draw(in:NSRect(x:center-38,y:70,width:76,height:76))
   icon.draw(in:NSRect(x:center-11,y:37,width:22,height:22))
   let title=NSAttributedString(string:names[state.rawValue],
         attributes:[.foregroundColor:NSColor.white,.font:NSFont.systemFont(ofSize:13,weight:.medium)])
   title.draw(at:NSPoint(x:center-title.size().width/2,y:13))
  }
  return true
 }
}

// Offline modes return before allocating an application, status item or timer.
if CommandLine.arguments.contains("--battery") {
 if let b = MacBattery.read() {
  print([b.label,b.healthLabel(MacBattery.readHealth())].filter { !$0.isEmpty }.joined(separator:"\n"))
 } else { print("无内置电池") }
 exit(0)
}
if let index=CommandLine.arguments.firstIndex(of:"--preview") {
 let path=CommandLine.arguments.dropFirst(index+1).first ?? "preview.png"
 try png(preview(),912).write(to:URL(fileURLWithPath:path),options:.atomic)
 print(path)
 exit(0)
}
if let i=CommandLine.arguments.firstIndex(of:"--icon"),i+1<CommandLine.arguments.count {
 func block(_ type:String,_ bytes:Data)->Data {
  var length=UInt32(bytes.count+8).bigEndian
  var out=Data(type.utf8)
  withUnsafeBytes(of:&length){out.append(contentsOf:$0)}
  out.append(bytes)
  return out
 }
 var contents=Data()
 for (key,side) in [("icp4",16),("icp5",32),("icp6",64),("ic07",128),("ic08",256),("ic09",512),("ic10",1024)]{
  contents.append(block(key,try png(cat(.ok,CGFloat(side)),side)))
 }
 try block("icns",contents).write(to:URL(fileURLWithPath:CommandLine.arguments[i+1]),options:.atomic)
 exit(0)
}
if CommandLine.arguments.contains("--check"){let r=inspect(nil,true);print(r.state.title,r.reason,r.detail);exit(r.state == .ok ? 0:1)}
let app=NSApplication.shared
let delegate=CatApp();app.delegate=delegate;app.setActivationPolicy(.accessory);app.run()
