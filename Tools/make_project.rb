# Xcode 프로젝트를 다시 만든다: gem install xcodeproj && ruby Tools/make_project.rb
require 'xcodeproj'
Dir.chdir(File.expand_path('..', __dir__))
APP_ID = 'kr.maenmom.squat.r7k2q'
project = Xcodeproj::Project.new('BodyweightSquat.xcodeproj')
project.build_configurations.each do |c|
  c.build_settings.merge!('APP_ID' => APP_ID, 'SWIFT_VERSION' => '5.0', 'CODE_SIGN_STYLE' => 'Automatic',
                          'MARKETING_VERSION' => '1.0', 'CURRENT_PROJECT_VERSION' => '1',
                          'GENERATE_INFOPLIST_FILE' => 'YES',
                          'INFOPLIST_KEY_CFBundleDisplayName' => '맨몸스쿼트',
                          'ASSETCATALOG_COMPILER_APPICON_NAME' => 'AppIcon',
                          'PRODUCT_NAME' => '$(TARGET_NAME)')
end
project.root_object.development_region = 'ko'
project.root_object.known_regions = ['ko', 'Base']
phone = project.new_target(:application, 'SquatPhone', :ios, '17.0', nil, :swift)
watch = project.new_target(:application, 'SquatWatch', :watchos, '10.0', nil, :swift)
add = lambda do |folder, targets|
  group = project.main_group.new_group(folder, folder)
  Dir.children(folder).sort.each do |name|
    ref = group.new_file(name)
    targets.each do |t|
      t.source_build_phase.add_file_reference(ref) if name.end_with?('.swift')
      t.resources_build_phase.add_file_reference(ref) if name.end_with?('.xcassets') || %w[Ski Run Sky Tour Press].include?(name)
    end
  end
end
add.call('Core', [phone, watch]); add.call('UI', [phone, watch]); add.call('Phone', [phone]); add.call('Watch', [watch])
phone.build_configurations.each do |c|
  c.build_settings.merge!('PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_ID)', 'TARGETED_DEVICE_FAMILY' => '1',
                          'INFOPLIST_FILE' => 'Phone/Info.plist',
                          'CODE_SIGN_ENTITLEMENTS' => 'Phone/Phone.entitlements',
                          'INFOPLIST_KEY_UIApplicationSceneManifest_Generation' => 'YES',
                          'INFOPLIST_KEY_UISupportedInterfaceOrientations' => 'UIInterfaceOrientationPortrait',
                          'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'])
end
watch.build_configurations.each do |c|
  c.build_settings.merge!('PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_ID).watchkitapp', 'TARGETED_DEVICE_FAMILY' => '4',
                          'INFOPLIST_FILE' => 'Watch/Info.plist', 'SKIP_INSTALL' => 'YES',
                          'CODE_SIGN_ENTITLEMENTS' => 'Watch/Watch.entitlements',
                          'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'])
end
# 자동으로 붙는 옛 SDK 경로의 Foundation 참조를 뺀다. Swift가 알아서 연결한다.
[phone, watch].each { |t| t.frameworks_build_phase.clear }
project.files.select { |f| f.path.end_with?('.framework') }.each(&:remove_from_project)
project.frameworks_group.clear
project.frameworks_group.remove_from_project
# 워치 앱을 폰 앱 안에 넣는다.
phone.add_dependency(watch)
embed = phone.new_copy_files_build_phase('Embed Watch Content')
embed.symbol_dst_subfolder_spec = :products_directory
embed.dst_path = '$(CONTENTS_FOLDER_PATH)/Watch'
embed.add_file_reference(watch.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
project.save
[phone, watch].each do |t|
  scheme = Xcodeproj::XCScheme.new
  scheme.add_build_target(t)
  scheme.set_launch_target(t)
  scheme.save_as(project.path, t.name, true)
end
