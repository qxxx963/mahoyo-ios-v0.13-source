# Build 427 — One-tap diagnostic export

Based on Build 426. This is a targeted UI change, not the previously proposed atlas optimization.

- The runner tools button and startup error alert now say `一键导出诊断` instead of copying diagnostics to the clipboard.
- The original runtime diagnostic format and arguments are preserved; build number is read from Info.plist. The exported UTF-8 TXT includes a UTC export timestamp.
- Each export gets a unique temporary directory and a timestamped `Mahoyo-Build427-diagnostic-...Z.txt` filename. The iOS share sheet can save the file or share it; it is not automatically uploaded. Temporary files are removed after share completion or cancellation. A process killed mid-share may leave temporary files subject to system cleanup.
- iPad popover has a source view and rect. Startup alert waits for dismissal before presenting the sheet. No changes to VM, audio, rendering, or image cache logic.

Validation: Linux ToolsDrawer, PerformanceHUDPolicy, FrontendUpdatePolicy, WarmCachePolicy tests passed. Static comparison confirmed all original diagnostic fields and format arguments, both button entries, UTF-8 file path and cleanup, and plist version. UIKit / Xcode compile and real device share sheet behavior have not been tested.
