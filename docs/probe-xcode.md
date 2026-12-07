# What the `xcode-27` runner actually ships

Written by `probe-xcode.yml` from the runner itself, commit `f48db1327f5dcfd13c03160d66356d93c997bbc1`.

```
=== host ===
ProductName:		macOS
ProductVersion:		27.0.1
BuildVersion:		26A434
arm64

=== installed Xcodes ===
/Applications/Xcode_27.0.0.app
/Applications/Xcode_27.0.app
/Applications/Xcode_27.1.0.app
/Applications/Xcode_27.1.app
/Applications/Xcode_27.2.0.app
/Applications/Xcode_27.2.app
/Applications/Xcode_27.app
/Applications/Xcode.app

=== active ===
/Applications/Xcode_27.1.app/Contents/Developer
Xcode 27.1
Build version 27A9275

=== swift ===
swift-driver version: 1.168.6 Apple Swift version 6.4 (swiftlang-6.4.0.34.1 clang-2100.3.34.1)
Target: arm64-apple-macosx27.0.0

=== simulator runtimes ===
== Runtimes ==
iOS 27.0 (27.0 - 24A434) - com.apple.CoreSimulator.SimRuntime.iOS-27-0
iOS 27.1 (27.1 - 24A94425) - com.apple.CoreSimulator.SimRuntime.iOS-27-1
iOS 27.2 (27.2 - 24B91016s) - com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4
iOS 27.2 (27.2 - 24B8117) - com.apple.CoreSimulator.SimRuntime.iOS-27-2
tvOS 27.0 (27.0 - 24J360) - com.apple.CoreSimulator.SimRuntime.tvOS-27-0
tvOS 27.2 (27.2 - 24K150) - com.apple.CoreSimulator.SimRuntime.tvOS-27-2
watchOS 27.0 (27.0 - 24R362) - com.apple.CoreSimulator.SimRuntime.watchOS-27-0
watchOS 27.2 (27.2 - 24S118) - com.apple.CoreSimulator.SimRuntime.watchOS-27-2
visionOS 27.0 (27.0 - 24M362) - com.apple.CoreSimulator.SimRuntime.xrOS-27-0
visionOS 27.2 (27.2 - 24N120) - com.apple.CoreSimulator.SimRuntime.xrOS-27-2

=== iphoneos SDKs ===
	iOS 27.1                      	-sdk iphoneos27.1
	Simulator - iOS 27.1          	-sdk iphonesimulator27.1
```
