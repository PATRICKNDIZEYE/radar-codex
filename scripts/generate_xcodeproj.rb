#!/usr/bin/env ruby

require "xcodeproj"
require "fileutils"

ROOT = File.expand_path("..", __dir__)
PROJECT_PATH = File.join(ROOT, "Radar.xcodeproj")

FileUtils.rm_rf(PROJECT_PATH)

project = Xcodeproj::Project.new(PROJECT_PATH)
project.root_object.attributes["LastSwiftUpdateCheck"] = "2620"
project.root_object.attributes["LastUpgradeCheck"] = "2620"

core_group = project.main_group.new_group("RadarCore", "Sources/RadarCore")
app_group = project.main_group.new_group("RadarApp", "Sources/RadarApp")

core_target = project.new_target(:framework, "RadarCore", :osx, "14.0")
app_target = project.new_target(:application, "Radar", :osx, "14.0")
app_target.add_dependency(core_target)
app_target.frameworks_build_phase.add_file_reference(core_target.product_reference)
embed_frameworks = app_target.new_copy_files_build_phase("Embed Frameworks")
embed_frameworks.dst_subfolder_spec = "10"
embedded_core = embed_frameworks.add_file_reference(core_target.product_reference)
embedded_core.settings = {
  "ATTRIBUTES" => ["CodeSignOnCopy", "RemoveHeadersOnCopy"]
}

Dir.glob(File.join(ROOT, "Sources/RadarCore/**/*.swift")).sort.each do |path|
  reference = core_group.new_file(path.delete_prefix("#{ROOT}/Sources/RadarCore/"))
  core_target.source_build_phase.add_file_reference(reference)
end

Dir.glob(File.join(ROOT, "Sources/RadarApp/**/*.swift")).sort.each do |path|
  reference = app_group.new_file(path.delete_prefix("#{ROOT}/Sources/RadarApp/"))
  app_target.source_build_phase.add_file_reference(reference)
end

grdb_package = project.new(
  Xcodeproj::Project::Object::XCRemoteSwiftPackageReference
)
grdb_package.repositoryURL = "https://github.com/groue/GRDB.swift.git"
grdb_package.requirement = {
  "kind" => "upToNextMajorVersion",
  "minimumVersion" => "7.10.0"
}
project.root_object.package_references << grdb_package

grdb_product = project.new(
  Xcodeproj::Project::Object::XCSwiftPackageProductDependency
)
grdb_product.package = grdb_package
grdb_product.product_name = "GRDB"
core_target.package_product_dependencies << grdb_product

grdb_build_file = project.new(
  Xcodeproj::Project::Object::PBXBuildFile
)
grdb_build_file.product_ref = grdb_product
core_target.frameworks_build_phase.files << grdb_build_file

project.build_configurations.each do |configuration|
  configuration.build_settings["MACOSX_DEPLOYMENT_TARGET"] = "14.0"
end

core_target.build_configurations.each do |configuration|
  settings = configuration.build_settings
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.ndizeye.radar.core"
  settings["PRODUCT_NAME"] = "RadarCore"
  settings["SWIFT_VERSION"] = "6.0"
  settings["SWIFT_STRICT_CONCURRENCY"] = "complete"
  settings["DEFINES_MODULE"] = "YES"
  settings["SKIP_INSTALL"] = "YES"
  settings["GENERATE_INFOPLIST_FILE"] = "YES"
end

app_target.build_configurations.each do |configuration|
  settings = configuration.build_settings
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.ndizeye.radar"
  settings["PRODUCT_NAME"] = "Radar"
  settings["SWIFT_VERSION"] = "6.0"
  settings["SWIFT_STRICT_CONCURRENCY"] = "complete"
  settings["GENERATE_INFOPLIST_FILE"] = "YES"
  settings["INFOPLIST_KEY_CFBundleDisplayName"] = "Radar"
  settings["INFOPLIST_KEY_LSApplicationCategoryType"] = "public.app-category.productivity"
  settings["INFOPLIST_KEY_LSUIElement"] = "YES"
  settings["ENABLE_HARDENED_RUNTIME"] = "YES"
  settings["CODE_SIGN_STYLE"] = "Automatic"
  settings["LD_RUNPATH_SEARCH_PATHS"] = [
    "$(inherited)",
    "@executable_path/../Frameworks"
  ]
end

project.save

scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(app_target, nil)
scheme.save_as(PROJECT_PATH, "Radar", true)

puts "Generated #{PROJECT_PATH}"
