# mcp-rspec

[![CI](https://github.com/nevrfl/mcp-rspec/actions/workflows/ci.yml/badge.svg?branch=master)](https://github.com/nevrfl/mcp-rspec/actions/workflows/ci.yml)

RSpec helpers and matchers for MCP tools built with the official Ruby `mcp` SDK.
They work with Rails applications and standalone Ruby projects.

## Installation

Add to your Gemfile:

```ruby
group :test do
  gem "mcp-rspec"
end
```

For the local package, use `gem "mcp-rspec", path: "../mcp-rspec"`.
Require the gem in your spec helper:

```ruby
require "mcp/rspec"
```

The gem includes its tool helpers for specs marked `type: :mcp` and infers
that type for files under `spec/mcp/`. The implicit RSpec subject is the
described tool class.

Configure another directory in `spec_helper.rb` or `rails_helper.rb` before
loading your spec files:

```ruby
RSpec.configure do |config|
  config.mcp_spec_path = "spec/tools"
end
```

Paths are relative to the Rails or standalone project root. You can also
provide an array such as `["spec/mcp", "spec/tools"]` to infer the type
in several directories, or set the value to `nil` to disable inference.
Explicit `type: :mcp` metadata works in any directory.

## Test a tool

```ruby
RSpec.describe CreateUserTool, type: :mcp do
  it "creates a user" do
    expect {
      call_tool(name: "John", email: "john@example.com")
    }.to change(User, :count).by(1)

    expect(tool_response).to be_tool_success
    expect(tool_response).to have_text(/created/i)
  end

  it { is_expected.to have_required_param(:email).of_type(:string) }
  it { is_expected.to have_param(:name).of_type(:string) }
end
```

`call_tool` returns the response and makes it available as `tool_response`.
It accepts keyword arguments or a hash:

```ruby
response = call_tool({ "name" => "John", "email" => "john@example.com" })
expect(response).to be_tool_success
```

Input arguments are round-tripped through JSON with symbolized keys. The
SDK's input validator checks the arguments before calling the tool. A
successful response is validated against its declared output schema by
default. Error responses are exempt from the success output schema.

For a diagnostic example that intentionally inspects an invalid output,
pass `validate_output: false`.

The helper directly invokes the tool class and uses the SDK's schemas.
Transport-level authorization, protocol negotiation, and notifications
are integration concerns that require a running server or separate
server-level tests.

### Server context

Override `server_context` per example group to provide application data:

```ruby
let(:server_context) { { current_user: user } }

it "uses the authenticated user" do
  call_tool(name: "John", email: "john@example.com")
  expect(tool_response).to be_tool_success
end
```

You can alternatively pass `server_context: ...` to an individual call.
A hash is wrapped in the SDK's `MCP::ServerContext`. An explicit context
object or nil is passed directly to tools that accept that keyword.
Tools without that keyword are supported.

## Matchers

### Tool contracts

```ruby
it { is_expected.to have_tool_name("create_user") }
it { is_expected.to have_tool_description(/creates/i) }
it { is_expected.to have_required_param(:email) }
it { is_expected.to have_required_param(:email).of_type(:string) }
it { is_expected.to have_param(:name).of_type(:string) }
it { is_expected.to have_param(:role).of_type(:string).with_enum("admin", "member") }
it { is_expected.to have_param(:name).with_description(/user name/i) }
it { is_expected.to have_annotation(:read_only_hint, false) }
it { is_expected.to accept_arguments(name: "John", email: "john@example.com") }
it { is_expected.not_to accept_arguments(name: "John") }
```

Both `have_param` and `have_required_param` support the same
`of_type`, `with_description` and `with_enum` chains. Multiple chains
can be combined in one assertion.

The same chains are available on `have_optional_param`:

```ruby
it { is_expected.to have_required_param(:age).of_type(:integer).with_minimum(18).with_maximum(100) }
it { is_expected.to have_optional_param(:email).of_type(:string).with_format(:email) }
it { is_expected.to have_param(:tags).of_type(:array).with_items_type(:string).with_min_items(1).with_max_items(5) }
it { is_expected.to have_optional_param(:limit).with_default(10) }
it { is_expected.to have_param(:name).with_min_length(3).with_max_length(100).with_pattern("^[A-Za-z]+$").with_examples("John", "Jane") }
```

The complete set of additional chains is `with_minimum`, `with_maximum`,
`with_format`, `with_items_type`, `with_default`, `with_min_length`,
`with_max_length`, `with_pattern`, `with_min_items`, `with_max_items`,
and `with_examples`. These check the schema keyword values exactly.

### Hint matchers

```ruby
it { is_expected.to have_read_only_hint(true) }
it { is_expected.to have_destructive_hint(false) }
it { is_expected.to have_idempotent_hint(true) }
it { is_expected.to have_open_world_hint(false) }

it do
  is_expected.to have_hints(
    read_only_hint: true,
    destructive_hint: false,
    idempotent_hint: true,
    open_world_hint: false
  )
end
```

`have_hints` accepts a hash and checks each supplied hint against the
tool's annotations; partial hashes also work. Hint names may be strings
or symbols.

### Schema fixtures

Put JSON or YAML schema fixtures under `spec/fixtures/mcp`.
For example, a fixture named `create_user.json`:

```json
{
  "type": "object",
  "properties": {
    "name": { "type": "string" },
    "email": { "type": "string" }
  },
  "required": ["name", "email"]
}
```

```ruby
it { is_expected.to match_schema_fixture }
it { is_expected.to match_input_schema_fixture("create_user.json") }
it { is_expected.to match_output_schema_fixture("create_user_output.yaml") }
```

With no filename, the input fixture uses the MCP tool name, and the output
fixture uses the tool name followed by `_output`. The matchers compare the
entire input or output schema structurally, using SDK normalization for
implicit JSON Schema defaults. A missing fixture raises a descriptive error.

Configure another fixture directory when needed:

```ruby
RSpec.configure do |config|
  config.mcp_fixture_path = "spec/support/mcp_schemas"
end
```

Relative paths are resolved from `Rails.root` when available, otherwise
from the current project directory.

### Responses

```ruby
expect(tool_response).to be_tool_success
expect(tool_response).to be_tool_error.with_message(/not authorized/i)
expect(tool_response).to have_text(/created/i)
expect(tool_response).to have_structured_content(a_hash_including(id: 1))
```

Use either positive or negative assertions as appropriate for the example.

## Development

```sh
bundle install
bundle exec rspec
gem build mcp-rspec.gemspec
```

The initial release is tested against MCP SDK 1.11.0 and RSpec 3.13.
See the [official MCP Ruby tool contract](https://ruby.sdk.modelcontextprotocol.io/server/tools/).

## License

MIT. See [LICENSE](LICENSE).
