require_relative "lib/mcp_rspec/version"

Gem::Specification.new do |spec|
  spec.name = "mcp-rspec"
  spec.version = McpRSpec::VERSION
  spec.authors = ["nevrfl"]
  spec.license = "MIT"
  spec.homepage = "https://github.com/nevrfl/mcp-rspec"
  spec.summary = "RSpec helpers and matchers for MCP tools"
  spec.description = "Exercise MCP tools and assert their input and output contracts with RSpec."
  spec.metadata = {
    "source_code_uri" => "#{spec.homepage}/tree/#{spec.version}",
    "documentation_uri" => "#{spec.homepage}/blob/#{spec.version}/README.md",
    "bug_tracker_uri" => "#{spec.homepage}/issues"
  }
  spec.required_ruby_version = ">= 2.7"
  spec.files = Dir["lib/**/*.rb", "README.md", "LICENSE"]
  spec.require_paths = ["lib"]
  spec.add_dependency "mcp", ">= 1.11", "< 2"
  spec.add_dependency "rspec-core", ">= 3.8", "< 4"
  spec.add_dependency "rspec-expectations", ">= 3.8", "< 4"
end
