# frozen_string_literal: true

RSpec.describe Hanami::CLI::Commands::App::Middleware, :app, :command do
  # TODO: better Hanami tear down
  after do
    app = Hanami.app
    app.remove_instance_variable(:@_router) if app.instance_variable_defined?(:@_router)
  end

  it "lists registered middleware" do
    command.call

    expect(output).to eq <<~OUTPUT
      /    Dry::Monitor::Rack::Middleware (instance)
      /    Hanami::Middleware::RenderErrors
      /    Rack::MethodOverride
      /    Hanami::Middleware::Assets
    OUTPUT
  end

  it "can include arguments" do
    command.call(with_arguments: true)

    expect(output).to include("args: []")
  end

  context "no router" do
    before do
      allow(Hanami.app).to receive(:router).and_return nil
    end

    it "outputs nothing" do
      command.call

      expect(output).to be_empty
    end
  end
end

RSpec.describe Hanami::CLI::Commands::App::Middleware, :app_integration, :command do
  before do
    with_directory(make_tmp_directory) do
      write "config/app.rb", <<~RUBY
        module TestApp
          class App < Hanami::App
          end
        end
      RUBY

      write "config/routes.rb", <<~RUBY
        require "hanami/routes"
        require "rack/head"

        module TestApp
          class Routes < Hanami::Routes
            get "/", to: "home.index"

            scope "admin" do
              use Rack::Head
              get "/", to: "admin.index"
            end
          end
        end
      RUBY

      require "hanami/setup"
      require "hanami/prepare"
    end
  end

  it "lists middleware added with `use` in a routes block with the block's path" do
    command.call

    expect(output).to match %r{^/admin\s+Rack::Head$}
  end
end
