#!/bin/zsh
# iPhone kabloyla bağlıyken: derle, yükle, aç.
set -e
cd "$(dirname "$0")"
DD=~/Library/Developer/Xcode/DerivedData/ARMobilya-cli
xcodebuild -project ARMobilya.xcodeproj -scheme ARMobilya -destination generic/platform=iOS -allowProvisioningUpdates -derivedDataPath $DD build -quiet
xcrun devicectl device install app --device 70E12DE6-B467-53EB-8142-23CEE8E6B062 $DD/Build/Products/Debug-iphoneos/ARMobilya.app
xcrun devicectl device process launch --terminate-existing --device 70E12DE6-B467-53EB-8142-23CEE8E6B062 com.abdullahtolak.armobilya
