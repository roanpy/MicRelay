import Foundation
var filter = PressFilter()
var count = 0
func check(_ result: Bool) {
    precondition(result, "failed test \(count + 1)")
    count += 1
}
check(!filter.accept(pressed: false, at: 0))
check(!filter.accept(pressed: true, at: 1))
check(!filter.accept(pressed: true, at: 1.02))
check(filter.accept(pressed: false, at: 1.1))
check(!filter.accept(pressed: true, at: 1.2))
check(!filter.accept(pressed: false, at: 1.25))
check(!filter.accept(pressed: true, at: 2))
check(!filter.accept(pressed: false, at: 3))
check(Route.select("com.openai.codex", systemOnly: false) == .codex)
check(Route.select("com.openai.codex", systemOnly: true) == .system)
check(Route.select("com.google.antigravity", systemOnly: false) == .system)
check(Route.select(nil, systemOnly: false) == .system)
check(!Submit.labels.contains("发送"))
check(!Submit.labels.contains("Send"))
check(Submit.labels.contains("Finish dictation and submit"))
for (enabled, same, age, n, expected) in [
    (true,true,1.0,1,true), (false,true,2,1,false), (true,false,2,1,false),
    (true,true,0.1,1,false), (true,true,301,1,false), (true,true,2,0,false), (true,true,2,2,false)
] {
    check(Submit.allowed(enabled: enabled, sameFocus: same, age: age, matches: n) == expected)
}
print("\(count) checks passed")
