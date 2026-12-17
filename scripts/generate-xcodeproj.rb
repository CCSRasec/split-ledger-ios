#!/usr/bin/env ruby
# Gera SplitLedger.xcodeproj a partir das pastas do repositório.
# Requer a gem xcodeproj (`gem install --user-install xcodeproj`). Rode de novo ao criar arquivos.
require 'xcodeproj'

ROOT = File.expand_path('..', __dir__)
PROJECT_PATH = File.join(ROOT, 'SplitLedger.xcodeproj')
APP_DIR = 'SplitLedger'
DEPLOYMENT_TARGET = '17.0'
BUNDLE_ID = 'dev.ccsrasec.splitledger'

project = Xcodeproj::Project.new(PROJECT_PATH)
project.root_object.attributes['LastSwiftUpdateCheck'] = '2700'
project.root_object.attributes['LastUpgradeCheck'] = '2700'
project.root_object.development_region = 'en'
project.root_object.known_regions = %w[en pt-BR Base]

target = project.new_target(:application, 'SplitLedger', :ios, DEPLOYMENT_TARGET)

app_group = project.main_group.new_group(APP_DIR, APP_DIR)
Dir.chdir(File.join(ROOT, APP_DIR)) do
  Dir.glob('**/*.swift').sort.each do |path|
    group = File.dirname(path).split('/').reject { |p| p == '.' }.reduce(app_group) do |parent, name|
      parent.children.find { |c| c.display_name == name && c.is_a?(Xcodeproj::Project::Object::PBXGroup) } ||
        parent.new_group(name, name)
    end
    target.source_build_phase.add_file_reference(group.new_reference(File.basename(path)))
  end
  resources = app_group.children.find { |c| c.display_name == 'Resources' } || app_group.new_group('Resources', 'Resources')
  %w[Assets.xcassets Localizable.xcstrings].each do |name|
    target.resources_build_phase.add_file_reference(resources.new_reference(name))
  end
end

package = project.new(Xcodeproj::Project::Object::XCLocalSwiftPackageReference)
package.relative_path = 'Packages/LedgerKit'
project.root_object.package_references << package
project.main_group.new_group('Packages').new_reference('Packages/LedgerKit').tap do |ref|
  ref.source_tree = 'SOURCE_ROOT'
  ref.last_known_file_type = 'wrapper'
  ref.name = 'LedgerKit'
end

%w[LedgerKit LedgerPersistence LedgerPresentation].each do |product|
  dependency = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
  dependency.product_name = product
  dependency.package = package
  target.package_product_dependencies << dependency
  build_file = project.new(Xcodeproj::Project::Object::PBXBuildFile)
  build_file.product_ref = dependency
  target.frameworks_build_phase.files << build_file
end

common = {
  'SWIFT_VERSION' => '6.0',
  'SWIFT_STRICT_CONCURRENCY' => 'complete',
  'SWIFT_APPROACHABLE_CONCURRENCY' => 'NO',
  'SWIFT_TREAT_WARNINGS_AS_ERRORS' => 'YES',
  'GCC_TREAT_WARNINGS_AS_ERRORS' => 'YES',
  'IPHONEOS_DEPLOYMENT_TARGET' => DEPLOYMENT_TARGET,
  'TARGETED_DEVICE_FAMILY' => '1,2',
  'PRODUCT_BUNDLE_IDENTIFIER' => BUNDLE_ID,
  'PRODUCT_NAME' => '$(TARGET_NAME)',
  'MARKETING_VERSION' => '1.0.0',
  'CURRENT_PROJECT_VERSION' => '1',
  'VERSIONING_SYSTEM' => 'apple-generic',
  'DEVELOPMENT_TEAM' => '',
  'CODE_SIGN_STYLE' => 'Automatic',
  'GENERATE_INFOPLIST_FILE' => 'YES',
  'INFOPLIST_KEY_CFBundleDisplayName' => 'Split Ledger',
  'INFOPLIST_KEY_LSApplicationCategoryType' => 'public.app-category.finance',
  'INFOPLIST_KEY_UILaunchScreen_Generation' => 'YES',
  'INFOPLIST_KEY_UIApplicationSceneManifest_Generation' => 'YES',
  'INFOPLIST_KEY_UISupportedInterfaceOrientations' => 'UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight',
  'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad' => 'UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight',
  'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon',
  'LOCALIZATION_PREFERS_STRING_CATALOGS' => 'YES',
  'SWIFT_EMIT_LOC_STRINGS' => 'YES',
  'ENABLE_USER_SCRIPT_SANDBOXING' => 'YES',
  'ENABLE_PREVIEWS' => 'YES',
  'LD_RUNPATH_SEARCH_PATHS' => '$(inherited) @executable_path/Frameworks'
}
target.build_configurations.each do |config|
  config.build_settings.merge!(common)
  config.build_settings['SWIFT_OPTIMIZATION_LEVEL'] = config.name == 'Debug' ? '-Onone' : '-O'
end
project.build_configurations.each do |config|
  config.build_settings['STRING_CATALOG_GENERATE_SYMBOLS'] = 'NO'
  config.build_settings['ENABLE_STRICT_OBJC_MSGSEND'] = 'YES'
  config.build_settings['CLANG_ENABLE_MODULES'] = 'YES'
end

project.save

scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(target, nil, launch_target: true)
scheme.save_as(PROJECT_PATH, 'SplitLedger', true)
puts "Gerado #{PROJECT_PATH}"
