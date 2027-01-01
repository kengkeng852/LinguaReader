require 'xcodeproj'
project=Xcodeproj::Project.new('LinguaLeaf.xcodeproj')
target=project.new_target(:application,'LinguaLeaf',:ios,'17.0')
project.files.select { |file| file.path&.end_with?('Foundation.framework') }.each do |file|
 file.source_tree='SDKROOT'
 file.path='System/Library/Frameworks/Foundation.framework'
end
target.build_configurations.each do |c|
 c.build_settings.merge!({
 'PRODUCT_BUNDLE_IDENTIFIER'=>'dev.lingualeaf.personal.reader',
 'PRODUCT_NAME'=>'LinguaLeaf',
 'SWIFT_VERSION'=>'5.0',
 'IPHONEOS_DEPLOYMENT_TARGET'=>'17.0',
 'CODE_SIGN_STYLE'=>'Automatic',
 'TARGETED_DEVICE_FAMILY'=>'1,2',
 'GENERATE_INFOPLIST_FILE'=>'YES',
 'MARKETING_VERSION'=>'1.0',
 'CURRENT_PROJECT_VERSION'=>'7',
 'INFOPLIST_KEY_CFBundleDisplayName'=>'LinguaReader',
 'INFOPLIST_KEY_UILaunchScreen_Generation'=>'YES',
 'INFOPLIST_KEY_UIApplicationSceneManifest_Generation'=>'YES',
 'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone'=>'UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight',
 'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad'=>'UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight',
 'ASSETCATALOG_COMPILER_APPICON_NAME'=>'AppIcon',
 'ENABLE_USER_SCRIPT_SANDBOXING'=>'YES'
 })
end
['Sources','Vendor/Sources/ZIPFoundation'].each do |path|
 group=project.new_group(File.basename(path),path)
 Dir.glob(path+'/*.swift').sort.each{|f| target.source_build_phase.add_file_reference(group.new_file(File.basename(f)))}
end
resources=project.new_group('Resources','Resources')
(Dir.glob("Resources/*") | %w[Resources/Personal.json Resources/Personal2.json Resources/Personal3.json]).sort.each{|f| target.resources_build_phase.add_file_reference(resources.new_file(File.basename(f)))}
ref=project.main_group.new_file("Books.xcconfig")
target.build_configurations.each{|c|c.base_configuration_reference=ref}
project.save
scheme=Xcodeproj::XCScheme.new
scheme.configure_with_targets(target,nil)
scheme.save_as(project.path,'LinguaLeaf',true)
loaded=Xcodeproj::Project.open(project.path)
loaded.targets.first.build_phases.flat_map(&:files_references).compact.each{|r| abort r.real_path.to_s unless File.exist?(r.real_path) || r.path.start_with?("Personal") || r.path.include?('framework')}
puts "Verified project with #{loaded.targets.first.source_build_phase.files.count} Swift sources"
