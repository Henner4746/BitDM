# Platzhalter fuer das Plugin "webcrypto" auf Mac und iPhone.
#
# WARUM: webcrypto kommt nur ueber unifiedpush -> unifiedpush_linux ->
# webpush_encryption herein und wird ausserhalb von Linux nie aufgerufen
# (docs/LINUX.md). Das echte Paket uebersetzt BoringSSL mit in die App: gut
# 200 C-Dateien, die niemand braucht und die niemand gegen neue Xcode-Fassungen
# prueft. Flutters Registrierung verlangt aber eine Klasse mit diesem Namen.
#
# Braucht BitDM webcrypto auf Apple-Geraeten je wirklich: diesen Ordner und die
# Zeilen dazu in ios/Podfile und macos/Podfile entfernen.
Pod::Spec.new do |s|
  s.name                  = 'webcrypto'
  s.version               = '0.0.1'
  s.summary               = 'Leerer Platzhalter, siehe Kommentar.'
  s.homepage              = 'https://github.com/Henner4746/BitDM'
  s.license               = { :type => 'AGPL-3.0' }
  s.author                = { 'Henrik' => '145707117+Henner4746@users.noreply.github.com' }
  s.source                = { :path => '.' }
  s.source_files          = 'Classes/**/*.swift'
  s.swift_version         = '5.0'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '12.0'
  s.pod_target_xcconfig   = { 'DEFINES_MODULE' => 'YES' }
end
