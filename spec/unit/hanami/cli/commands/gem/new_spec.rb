# frozen_string_literal: true

RSpec.describe Hanami::CLI::Commands::Gem::New do
  subject do
    described_class.new(bundler:, stdout:, stderr:, fs:, system_call:)
  end

  let(:bundler) { Hanami::CLI::Bundler.new(fs:) }
  let(:stdout) { StringIO.new }
  let(:stderr) { StringIO.new }
  let(:fs) { Hanami::CLI::Files.new(memory: true, stdout:) }
  let(:inflector) { Dry::Inflector.new }
  let(:system_call) { instance_double(Hanami::CLI::SystemCall, call: successful_system_call_result) }
  let(:app) { "bookshelf" }
  let(:kwargs) do
    {head: hanami_head, skip_assets:, skip_db:, skip_view:, skip_mailer:, skip_git:, database:}
  end

  let(:hanami_head) { false }
  let(:skip_assets) { false }
  let(:skip_db) { false }
  let(:skip_view) { false }
  let(:skip_mailer) { false }
  let(:skip_git) { false }
  let(:database) { nil }

  let(:output) { stdout.rewind && stdout.read.chomp }

  before do
    allow(bundler).to receive(:bundle).with(a_string_starting_with("binstubs"))
      .and_return(successful_system_call_result)

    # The generated files differ on JRuby. Expect the CRuby files unless an example says otherwise,
    # so these specs pass on either Ruby.
    #
    # Stub the constant within Context only, which its own lookup finds first. Stubbing the global
    # constant would break other code, such as JRuby loading its native extensions.
    stub_const("Hanami::CLI::Generators::Context::RUBY_ENGINE", "ruby")
  end

  it "normalizes app name" do
    expect(bundler).to receive(:install!)
      .at_least(1)
      .and_return(true)

    expect(bundler).to receive(:exec)
      .with("hanami install")
      .at_least(1)
      .and_return(successful_system_call_result)

    app_name = "HanamiTeam"
    app = "hanami_team"
    module_name = "HanamiTeam"
    subject.call(app: app_name)

    expect(fs.directory?(app)).to be(true)
    expect(fs.read("#{app}/config/app.rb")).to include("module #{module_name}")

    app_name = "Rubygems"
    app = "rubygems"
    module_name = "Rubygems"
    subject.call(app: app_name)

    expect(fs.directory?(app)).to be(true)
    expect(fs.read("#{app}/config/app.rb")).to include("module #{module_name}")

    app_name = "CodeInsights"
    app = "code_insights"
    module_name = "CodeInsights"
    subject.call(app: app_name)

    expect(fs.directory?(app)).to be(true)
    expect(fs.read("#{app}/config/app.rb")).to include("module #{module_name}")

    app_name = "hanamirb.org"
    app = "hanamirb.org"
    module_name = "Hanamirborg"
    subject.call(app: app_name)

    expect(fs.directory?(app)).to be(true)
    expect(fs.read("#{app}/config/app.rb")).to include("module #{module_name}")
  end

  it "keeps hyphens in the app directory" do
    subject.call(app: "example-project", skip_install: true)

    expect(fs.directory?("example-project")).to be(true)
    expect(fs.read("example-project/config/app.rb")).to include("module ExampleProject")
    expect(fs.exist?("example-project/lib/example_project/types.rb")).to be(true)
    expect(output).to include("Creating your new Hanami app in example-project/")
    expect(output).to include("$ cd example-project\n")
  end

  it "underscores each hyphen-separated part of the app directory" do
    subject.call(app: "Hanami-Team", skip_install: true)

    expect(fs.directory?("hanami-team")).to be(true)
    expect(fs.read("hanami-team/config/app.rb")).to include("module HanamiTeam")
  end

  it "drops leading and trailing non-alphanumeric characters from the app name" do
    %w[foo- -foo _foo_ foo/ .foo --foo foo__ -_.foo/-].each do |app|
      subject.call(app:, skip_install: true)

      expect(fs.directory?("foo")).to be(true)
      expect(fs.read("foo/config/app.rb")).to include("module Foo")
      expect(fs.exist?("foo/lib/foo/types.rb")).to be(true)

      fs.delete_directory("foo")
    end
  end

  it "collapses repeated non-alphanumeric characters in the app name" do
    {"foo--bar" => "foo-bar", "foo__bar" => "foo_bar", "foo-_bar" => "foo-bar"}.each do |app, directory|
      subject.call(app:, skip_install: true)

      expect(fs.directory?(directory)).to be(true)
      expect(fs.read("#{directory}/config/app.rb")).to include("module FooBar")
      expect(fs.exist?("#{directory}/lib/foo_bar/types.rb")).to be(true)

      fs.delete_directory(directory)
    end
  end

  it "forbids certain confusing app names" do
    %w[app slice].each do |forbidden_name|
      expect {
        subject.call(app: forbidden_name)
      }.to raise_error(
        Hanami::CLI::ForbiddenAppNameError,
        "Cannot create new Hanami app with the name: `#{forbidden_name}'"
      )
    end
  end

  it "forbids app names with no alphanumeric characters" do
    %w[- ___ .].each do |forbidden_name|
      expect {
        subject.call(app: forbidden_name)
      }.to raise_error(
        Hanami::CLI::ForbiddenAppNameError,
        "Cannot create new Hanami app with the name: `#{forbidden_name}'"
      )
    end
  end

  it "generates an app" do
    expect(bundler).to receive(:install!)
      .and_return(true)

    expect(bundler).to receive(:exec)
      .with("hanami install")
      .and_return(successful_system_call_result)

    expect(system_call).to receive(:call).with("npm", ["install"])

    subject.call(app: app, **kwargs)

    expect(fs.directory?(app)).to be(true)
    # The opening line starts the output, with no blank line above it
    expect(output).to start_with(
      "Creating your new Hanami app in #{app}/\n" \
      "\n" \
      "Generating files\n" \
      "  create  .gitignore\n"
    )
    # Later headings have a blank line above them
    expect(output).to include("\n\nInstalling\n")
    expect(output).to include("  ✓ bundle install")
    expect(output).to include("  ✓ npm install")
    expect(output).to include("  ✓ hanami install")

    fs.chdir(app) do
      # .gitignore
      gitignore = <<~EXPECTED
        .env*.local
        log/*
        public/*
        !public/404.html
        !public/500.html
        node_modules/
        db/*.sqlite*
      EXPECTED
      expect(fs.read(".gitignore")).to eq(gitignore)
      expect(output).to include("create  .gitignore")

      # .env
      env = <<~EXPECTED
        # This is checked into source control, so put sensitive values into `.env.local`.
        #
        # See https://hanakai.org/learn/hanami/app/settings for how `.env` files are loaded.

        DATABASE_URL=sqlite://db/#{app}.sqlite

        # SMTP delivery for Hanami Mailer (in development and production envs only).
        #
        # See https://hanakai.org/learn/hanami/mailers for details.
        #
        # Set these in `.env.local` or another `.env` file not checked into source control.
        #
        # SMTP_ADDRESS=smtp.example.com
        # SMTP_PORT=587
        # SMTP_USERNAME=mailer@example.com
        # SMTP_PASSWORD=s3cr3t
        # SMTP_AUTHENTICATION=plain
      EXPECTED
      expect(fs.read(".env")).to eq(env)
      expect(output).to include("create  .env")

      # README.md
      readme = <<~EXPECTED
        # #{inflector.camelize(app)}

        🌸 Welcome to your Hanami app!

        ## Getting started

        - Set up the project with `bin/setup`
        - Run the server with `bin/dev`
        - Visit the app at [http://localhost:2300](http://localhost:2300)
        - Run the tests with `bundle exec rake`

        ## Useful links

        - [Hanami](https://hanakai.org/hanami)
        - [Hanami guides](https://hanakai.org/learn#hanami)
      EXPECTED
      expect(fs.read("README.md")).to eq(readme)
      expect(output).to include("create  README.md")

      # Gemfile
      hanami_version = Hanami::CLI::Generators::Version.gem_requirement
      gemfile = <<~EXPECTED
        # frozen_string_literal: true

        source "https://rubygems.org"

        gem "hanami", "#{hanami_version}"
        gem "hanami-assets", "#{hanami_version}"
        gem "hanami-action", "#{hanami_version}"
        gem "hanami-db", "#{hanami_version}"
        gem "hanami-mailer", "#{hanami_version}"
        gem "hanami-router", "#{hanami_version}"
        gem "hanami-view", "#{hanami_version}"

        gem "dry-types", "~> 1.7"
        gem "dry-operation", ">= 1.2.0"
        gem "dry-validation", "~> 1.12"
        gem "i18n", "~> 1.14"
        gem "puma", ">= 7.1"
        gem "rake"
        gem "sqlite3"

        group :development do
          gem "hanami-webconsole", "#{hanami_version}"
        end

        group :development, :test do
          gem "dotenv"
          # Syntax highlighting SQL logs
          gem "rouge"
        end

        group :cli, :development do
          gem "hanami-reloader", "#{hanami_version}"
        end

        group :cli, :development, :test do
          gem "hanami-rspec", "#{hanami_version}"
        end
      EXPECTED
      expect(fs.read("Gemfile")).to eq(gemfile)
      expect(output).to include("create  Gemfile")

      # package.json
      hanami_npm_version = Hanami::CLI::Generators::Version.npm_package_requirement
      esbuild_npm_version = Hanami::CLI::Generators::Context::ESBUILD_NPM_REQUIREMENT
      package_json = <<~EXPECTED
        {
          "name": "#{app}",
          "private": true,
          "type": "module",
          "dependencies": {
            "esbuild": "#{esbuild_npm_version}",
            "hanami-assets": "#{hanami_npm_version}"
          }
        }
      EXPECTED
      expect(fs.read("package.json")).to eq(package_json)
      expect(output).to include("create  package.json")

      # Procfile.dev
      procfile = <<~EXPECTED
        web: bundle exec hanami server
        assets: bundle exec hanami assets watch
      EXPECTED
      expect(fs.read("Procfile.dev")).to eq(procfile)
      expect(output).to include("create  Procfile.dev")

      # Rakefile
      rakefile = <<~EXPECTED
        # frozen_string_literal: true

        require "hanami/rake_tasks"

        # Add your custom rake tasks to the lib/tasks directory
        Rake.add_rakelib "lib/tasks"
      EXPECTED
      expect(fs.read("Rakefile")).to eq(rakefile)
      expect(output).to include("create  Rakefile")

      # config.ru
      config_ru = <<~EXPECTED
        # frozen_string_literal: true

        require "hanami/boot"

        run Hanami.app
      EXPECTED
      expect(fs.read("config.ru")).to eq(config_ru)
      expect(output).to include("create  config.ru")

      # bin/dev
      bin_dev = <<~EXPECTED
        #!/usr/bin/env sh

        if ! gem list foreman -i --silent; then
          echo "Installing foreman..."
          gem install foreman
        fi

        exec foreman start -f Procfile.dev --env=/dev/null "$@"
      EXPECTED
      expect(fs.read("bin/dev")).to eq(bin_dev)
      expect(fs.executable?("bin/dev")).to be(true)
      expect(output).to include("create  bin/dev")

      # bin/setup
      bin_setup = <<~EXPECTED
        #!/usr/bin/env bash
        set -euo pipefail
        IFS=$'\\n\\t'

        # This script is a way to set up and keep your development environment updated
        # automatically. It is meant to be idempotent so that you can run it at any
        # time to get the same result. Add any new necessary setup steps to this file
        # as your application evolves.

        announce() {
          local bold='\\033[1m'
          local reset='\\033[0m'
          printf "${bold}${1}${reset}\\n"
        }

        announce "Running bundle install..."
        bundle check || bundle install

        announce "\\nRunning npm install..."
        npm install

        announce "\\nPreparing the database..."
        hanami db prepare

        announce "\\n🌸 Setup complete!"
      EXPECTED
      expect(fs.read("bin/setup")).to eq(bin_setup)
      expect(fs.executable?("bin/setup")).to be(true)
      expect(output).to include("create  bin/setup")

      # config/app.rb
      hanami_app = <<~EXPECTED
        # frozen_string_literal: true

        require "hanami"

        module Bookshelf
          class App < Hanami::App
          end
        end
      EXPECTED
      expect(fs.read("config/app.rb")).to eq(hanami_app)
      expect(output).to include("create  config/app.rb")

      # config/assets.js
      assets = <<~EXPECTED
        import * as assets from "hanami-assets";

        // Assets are managed by esbuild (https://esbuild.github.io), and can be
        // customized below.
        //
        // Learn more at https://hanakai.org/learn/hanami/assets/customization/.

        await assets.run({
          esbuildOptionsFn: (args, esbuildOptions) => {
            // Customize your `esbuildOptions` here.
            //
            // Use the `args.watch` boolean as a condition to apply different options
            // when running `hanami assets watch` vs `hanami assets compile`.

            return esbuildOptions;
          },
        });
      EXPECTED
      expect(fs.read("config/assets.js")).to eq(assets)
      expect(output).to include("create  config/assets.js")

      # config/settings.rb
      settings = <<~EXPECTED
        # frozen_string_literal: true

        module Bookshelf
          class Settings < Hanami::Settings
            # Define your app settings here, for example:
            #
            # setting :my_flag, default: false, constructor: Types::Params::Bool
          end
        end
      EXPECTED
      expect(fs.read("config/settings.rb")).to eq(settings)
      expect(output).to include("create  config/settings.rb")

      # config/routes.rb
      routes = <<~EXPECTED
        # frozen_string_literal: true

        module Bookshelf
          class Routes < Hanami::Routes
            # Add your routes here. See https://hanakai.org/learn/hanami/routing/ for details.
          end
        end
      EXPECTED
      expect(fs.read("config/routes.rb")).to eq(routes)
      expect(output).to include("create  config/routes.rb")

      # config/puma.rb
      puma = <<~EXPECTED
        # frozen_string_literal: true

        #
        # Environment and port
        #
        port ENV.fetch("HANAMI_PORT", 2300)
        environment ENV.fetch("HANAMI_ENV", "development")

        #
        # Threads within each Puma/Ruby process (aka worker)
        #

        # Configure the minimum and maximum number of threads to use to answer requests.
        max_threads_count = ENV.fetch("HANAMI_MAX_THREADS", 5)
        min_threads_count = ENV.fetch("HANAMI_MIN_THREADS") { max_threads_count }

        threads min_threads_count, max_threads_count

        #
        # Workers (aka Puma/Ruby processes)
        #

        puma_concurrency = Integer(ENV.fetch("HANAMI_WEB_CONCURRENCY", 0))
        puma_cluster_mode = puma_concurrency > 1

        # How many worker (Puma/Ruby) processes to run.
        # Typically this is set to the number of available cores.
        workers puma_concurrency

        #
        # Cluster mode (aka multiple workers)
        #

        if puma_cluster_mode
          # Code to run immediately before master process forks workers (once on boot).
          #
          # These hooks can block if necessary to wait for background operations unknown
          # to puma to finish before the process terminates. This can be used to close
          # any connections to remote servers (database, redis, …) that were opened when
          # preloading the code.
          before_fork do
            Hanami.shutdown
          end
        end
      EXPECTED
      expect(fs.read("config/puma.rb")).to eq(puma)
      expect(output).to include("create  config/puma.rb")

      # config/i18n/en.yml
      i18n = <<~EXPECTED
        # Add your translations here. See https://hanakai.org/learn/hanami/i18n for details.
        en:
          hello: "Hello"
      EXPECTED
      expect(fs.read("config/i18n/en.yml")).to eq(i18n)
      expect(output).to include("create  config/i18n/en.yml")

      # lib/tasks/.keep
      tasks_keep = <<~EXPECTED
      EXPECTED
      expect(fs.read("lib/tasks/.keep")).to eq(tasks_keep)
      expect(output).to include("create  lib/tasks/\n")

      # app/action.rb
      action = <<~EXPECTED
        # auto_register: false
        # frozen_string_literal: true

        require "hanami/action"
        require "dry/monads"

        module #{inflector.camelize(app)}
          class Action < Hanami::Action
            # Provide `Success` and `Failure` for pattern matching on operation results
            include Dry::Monads[:result]
          end
        end
      EXPECTED
      expect(fs.read("app/action.rb")).to eq(action)
      expect(output).to include("create  app/action.rb")

      # app/mailer.rb
      mailer = <<~RUBY
        # auto_register: false
        # frozen_string_literal: true

        require "hanami/mailer"

        module #{inflector.camelize(app)}
          class Mailer < Hanami::Mailer
            # Add common mailer behavior here, such as a default sender:
            #
            # from "noreply@example.com"
            #
            # See https://hanakai.org/learn/hanami/mailers for details.
          end
        end
      RUBY
      expect(fs.read("app/mailer.rb")).to eq(mailer)
      expect(output).to include("create  app/mailer.rb")
      expect(fs.read("app/mailers/.keep")).to eq("")
      expect(output).to include("create  app/mailers/\n")

      # app/view.rb
      view = <<~RUBY
        # auto_register: false
        # frozen_string_literal: true

        require "hanami/view"

        module #{inflector.camelize(app)}
          class View < Hanami::View
          end
        end
      RUBY
      expect(fs.read("app/view.rb")).to eq(view)
      expect(output).to include("create  app/view.rb")

      # app/views/helpers.rb
      helpers = <<~RUBY
        # auto_register: false
        # frozen_string_literal: true

        module #{inflector.camelize(app)}
          module Views
            module Helpers
              # Add your view helpers here
            end
          end
        end
      RUBY
      expect(fs.read("app/views/helpers.rb")).to eq(helpers)
      expect(output).to include("create  app/views/helpers.rb")

      # app/templates/layouts/app.html.erb
      layout = <<~ERB
        <!DOCTYPE html>
        <html lang="en">
          <head>
            <meta charset="UTF-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <title>#{inflector.humanize(app)}</title>
            <%= favicon_tag %>
            <%= stylesheet_tag "app" %>
          </head>
          <body>
            <%= yield %>
            <%= javascript_tag "app" %>
          </body>
        </html>
      ERB
      expect(fs.read("app/templates/layouts/app.html.erb")).to eq(layout)
      expect(output).to include("create  app/templates/layouts/app.html.erb")

      # app/assets/js/app.js
      app_js = <<~EXPECTED
        import "../css/app.css";
      EXPECTED
      expect(fs.read("app/assets/js/app.js")).to eq(app_js)
      expect(output).to include("create  app/assets/js/app.js")

      # app/assets/css/app.css
      app_css = <<~EXPECTED
        body {
          background-color: #fff;
          color: #000;
          font-family: sans-serif;
        }
      EXPECTED
      expect(fs.read("app/assets/css/app.css")).to eq(app_css)
      expect(output).to include("create  app/assets/css/app.css")

      # app/assets/images/favicon.ico
      expect(fs.exist?("app/assets/images/favicon.ico")).to be(true)

      # lib/bookshelf/types.rb
      types = <<~EXPECTED
        # frozen_string_literal: true

        require "dry/types"

        module #{inflector.camelize(app)}
          Types = Dry.Types(default: :strict)

          module Types
            # Define your custom types here
          end
        end
      EXPECTED
      expect(fs.read("lib/#{app}/types.rb")).to eq(types)
      expect(output).to include("create  lib/bookshelf/types.rb")

      # app/operation.rb
      action = <<~EXPECTED
        # auto_register: false
        # frozen_string_literal: true

        require "dry/operation"

        module #{inflector.camelize(app)}
          class Operation < Dry::Operation
          end
        end
      EXPECTED
      expect(fs.read("app/operation.rb")).to eq(action)
      expect(output).to include("create  app/operation.rb")

      # public/ error pages
      expect(fs.read("public/404.html")).to include %(<title>The page you were looking for doesn’t exist (404)</title>)
      expect(fs.read("public/500.html")).to include %(<title>We’re sorry, but something went wrong (500)</title>)
    end
  end

  context "with head" do
    let(:hanami_head) { true }

    it "generates a new app with Gemfile pointing to hanami HEAD" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install --head")
        .and_return(successful_system_call_result)

      subject.call(app: app, **kwargs)

      expect(fs.directory?(app)).to be(true)

      fs.chdir(app) do
        # Gemfile
        gemfile = <<~EXPECTED
          # frozen_string_literal: true

          source "https://rubygems.org"

          gem "hanami", github: "hanami/hanami", branch: "main"
          gem "hanami-cli", github: "hanami/hanami-cli", branch: "main"
          gem "hanami-utils", github: "hanami/hanami-utils", branch: "main"
          gem "hanami-assets", github: "hanami/hanami-assets", branch: "main"
          gem "hanami-action", github: "hanami/hanami-action", branch: "main"
          gem "hanami-db", github: "hanami/hanami-db", branch: "main"
          gem "hanami-mailer", github: "hanami/hanami-mailer", branch: "main"
          gem "hanami-router", github: "hanami/hanami-router", branch: "main"
          gem "hanami-view", github: "hanami/hanami-view", branch: "main"

          gem "dry-types", "~> 1.7"
          gem "dry-operation", ">= 1.2.0"
          gem "dry-validation", "~> 1.12"
          gem "i18n", "~> 1.14"
          gem "puma", ">= 7.1"
          gem "rake"
          gem "sqlite3"

          group :development do
            gem "hanami-webconsole", github: "hanami/hanami-webconsole", branch: "main"
          end

          group :development, :test do
            gem "dotenv"
            # Syntax highlighting SQL logs
            gem "rouge"
          end

          group :cli, :development do
            gem "hanami-reloader", github: "hanami/hanami-reloader", branch: "main"
          end

          group :cli, :development, :test do
            gem "hanami-rspec", github: "hanami/hanami-rspec", branch: "main"
          end
        EXPECTED
        expect(fs.read("Gemfile")).to eq(gemfile)
        expect(output).to include("create  Gemfile")
      end
    end
  end

  context "with gem-source" do
    context "with gem.coop" do
      it "generates an app with gem.coop as gem source and scoped sources" do
        expect(bundler).to receive(:install!)
          .and_return(true)

        expect(bundler).to receive(:exec)
          .with("hanami install")
          .and_return(successful_system_call_result)

        expect(system_call).to receive(:call).with("npm", ["install"])

        subject.call(app: app, **kwargs.merge(gem_source: "gem.coop"))

        expect(fs.directory?(app)).to be(true)

        fs.chdir(app) do
          hanami_version = Hanami::CLI::Generators::Version.gem_requirement
          gemfile = <<~EXPECTED
            # frozen_string_literal: true

            source "https://gem.coop"

            source "https://gem.coop/@hanami" do
              gem "hanami", "#{hanami_version}"
              gem "hanami-assets", "#{hanami_version}"
              gem "hanami-action", "#{hanami_version}"
              gem "hanami-db", "#{hanami_version}"
              gem "hanami-router", "#{hanami_version}"
              gem "hanami-view", "#{hanami_version}"
            end

            source "https://gem.coop/@dry" do
              gem "dry-types", "~> 1.7"
              gem "dry-operation", ">= 1.2.0"
              gem "dry-validation", "~> 1.12"
            end

            gem "i18n", "~> 1.14"
            gem "puma", ">= 7.1"
            gem "rake"
            gem "sqlite3"

            group :development do
              gem "hanami-webconsole", "#{hanami_version}", source: "https://gem.coop/@hanami"
            end

            group :development, :test do
              gem "dotenv"
              # Syntax highlighting SQL logs
              gem "rouge"
            end

            group :cli, :development do
              gem "hanami-reloader", "#{hanami_version}", source: "https://gem.coop/@hanami"
            end

            group :cli, :development, :test do
              gem "hanami-rspec", "#{hanami_version}", source: "https://gem.coop/@hanami"
            end
          EXPECTED
          expect(fs.read("Gemfile")).to eq(gemfile)
        end
      end
    end

    context "without scheme" do
      it "generates an app with a custom gem source" do
        expect(bundler).to receive(:install!)
          .and_return(true)

        expect(bundler).to receive(:exec)
          .with("hanami install")
          .and_return(successful_system_call_result)

        subject.call(app: app, **kwargs.merge(gem_source: "gem.coop"))

        expect(fs.directory?(app)).to be(true)

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to match('source "https://gem.coop"')
        end
      end
    end

    context "with scheme" do
      it "generates an app with a custom gem source" do
        expect(bundler).to receive(:install!)
          .and_return(true)

        expect(bundler).to receive(:exec)
          .with("hanami install")
          .and_return(successful_system_call_result)

        subject.call(app: app, **kwargs.merge(gem_source: "http://gem.local"))

        expect(fs.directory?(app)).to be(true)

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to match('source "http://gem.local"')
        end
      end
    end
  end

  context "default configuration" do
    it "generates an app with hanami-assets and hanami-db" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install")
        .and_return(successful_system_call_result)

      expect(system_call).to receive(:call).with("npm", ["install"])

      subject.call(app: app, **kwargs)

      expect(fs.directory?(app)).to be(true)
      expect(output).to include("Creating your new Hanami app in #{app}/")
      expect(output).to include("  ✓ bundle install")
      expect(output).to include("  ✓ npm install")
      expect(output).to include("  ✓ hanami install")

      fs.chdir(app) do
        # .gitignore
        gitignore = <<~EXPECTED
          .env*.local
          log/*
          public/*
          !public/404.html
          !public/500.html
          node_modules/
          db/*.sqlite*
        EXPECTED
        expect(fs.read(".gitignore")).to eq(gitignore)
        expect(output).to include("create  .gitignore")

        # .env
        env = <<~EXPECTED
          # This is checked into source control, so put sensitive values into `.env.local`.
          #
          # See https://hanakai.org/learn/hanami/app/settings for how `.env` files are loaded.

          DATABASE_URL=sqlite://db/#{app}.sqlite

          # SMTP delivery for Hanami Mailer (in development and production envs only).
          #
          # See https://hanakai.org/learn/hanami/mailers for details.
          #
          # Set these in `.env.local` or another `.env` file not checked into source control.
          #
          # SMTP_ADDRESS=smtp.example.com
          # SMTP_PORT=587
          # SMTP_USERNAME=mailer@example.com
          # SMTP_PASSWORD=s3cr3t
          # SMTP_AUTHENTICATION=plain
        EXPECTED
        expect(fs.read(".env")).to eq(env)
        expect(output).to include("create  .env")

        # README.md
        readme = <<~EXPECTED
          # #{inflector.camelize(app)}

          🌸 Welcome to your Hanami app!

          ## Getting started

          - Set up the project with `bin/setup`
          - Run the server with `bin/dev`
          - Visit the app at [http://localhost:2300](http://localhost:2300)
          - Run the tests with `bundle exec rake`

          ## Useful links

          - [Hanami](https://hanakai.org/hanami)
          - [Hanami guides](https://hanakai.org/learn#hanami)
        EXPECTED
        expect(fs.read("README.md")).to eq(readme)
        expect(output).to include("create  README.md")

        # Gemfile
        hanami_version = Hanami::CLI::Generators::Version.gem_requirement
        gemfile = <<~EXPECTED
          # frozen_string_literal: true

          source "https://rubygems.org"

          gem "hanami", "#{hanami_version}"
          gem "hanami-assets", "#{hanami_version}"
          gem "hanami-action", "#{hanami_version}"
          gem "hanami-db", "#{hanami_version}"
          gem "hanami-mailer", "#{hanami_version}"
          gem "hanami-router", "#{hanami_version}"
          gem "hanami-view", "#{hanami_version}"

          gem "dry-types", "~> 1.7"
          gem "dry-operation", ">= 1.2.0"
          gem "dry-validation", "~> 1.12"
          gem "i18n", "~> 1.14"
          gem "puma", ">= 7.1"
          gem "rake"
          gem "sqlite3"

          group :development do
            gem "hanami-webconsole", "#{hanami_version}"
          end

          group :development, :test do
            gem "dotenv"
            # Syntax highlighting SQL logs
            gem "rouge"
          end

          group :cli, :development do
            gem "hanami-reloader", "#{hanami_version}"
          end

          group :cli, :development, :test do
            gem "hanami-rspec", "#{hanami_version}"
          end
        EXPECTED
        expect(fs.read("Gemfile")).to eq(gemfile)
        expect(output).to include("create  Gemfile")

        # package.json
        hanami_npm_version = Hanami::CLI::Generators::Version.npm_package_requirement
        esbuild_npm_version = Hanami::CLI::Generators::Context::ESBUILD_NPM_REQUIREMENT
        package_json = <<~EXPECTED
          {
            "name": "#{app}",
            "private": true,
            "type": "module",
            "dependencies": {
              "esbuild": "#{esbuild_npm_version}",
              "hanami-assets": "#{hanami_npm_version}"
            }
          }
        EXPECTED
        expect(fs.read("package.json")).to eq(package_json)
        expect(output).to include("create  package.json")

        # Procfile.dev
        procfile = <<~EXPECTED
          web: bundle exec hanami server
          assets: bundle exec hanami assets watch
        EXPECTED
        expect(fs.read("Procfile.dev")).to eq(procfile)
        expect(output).to include("create  Procfile.dev")

        # Rakefile
        rakefile = <<~EXPECTED
          # frozen_string_literal: true

          require "hanami/rake_tasks"

          # Add your custom rake tasks to the lib/tasks directory
          Rake.add_rakelib "lib/tasks"
        EXPECTED
        expect(fs.read("Rakefile")).to eq(rakefile)
        expect(output).to include("create  Rakefile")

        # config.ru
        config_ru = <<~EXPECTED
          # frozen_string_literal: true

          require "hanami/boot"

          run Hanami.app
        EXPECTED
        expect(fs.read("config.ru")).to eq(config_ru)
        expect(output).to include("create  config.ru")

        # bin/dev
        bin_dev = <<~EXPECTED
          #!/usr/bin/env sh

          if ! gem list foreman -i --silent; then
            echo "Installing foreman..."
            gem install foreman
          fi

          exec foreman start -f Procfile.dev --env=/dev/null "$@"
        EXPECTED
        expect(fs.read("bin/dev")).to eq(bin_dev)
        expect(fs.executable?("bin/dev")).to be(true)
        expect(output).to include("create  bin/dev")

        # bin/setup
        bin_setup = <<~EXPECTED
          #!/usr/bin/env bash
          set -euo pipefail
          IFS=$'\\n\\t'

          # This script is a way to set up and keep your development environment updated
          # automatically. It is meant to be idempotent so that you can run it at any
          # time to get the same result. Add any new necessary setup steps to this file
          # as your application evolves.

          announce() {
            local bold='\\033[1m'
            local reset='\\033[0m'
            printf "${bold}${1}${reset}\\n"
          }

          announce "Running bundle install..."
          bundle check || bundle install

          announce "\\nRunning npm install..."
          npm install

          announce "\\nPreparing the database..."
          hanami db prepare

          announce "\\n🌸 Setup complete!"
        EXPECTED
        expect(fs.read("bin/setup")).to eq(bin_setup)
        expect(fs.executable?("bin/setup")).to be(true)
        expect(output).to include("create  bin/setup")

        # config/app.rb
        hanami_app = <<~EXPECTED
          # frozen_string_literal: true

          require "hanami"

          module Bookshelf
            class App < Hanami::App
            end
          end
        EXPECTED
        expect(fs.read("config/app.rb")).to eq(hanami_app)
        expect(output).to include("create  config/app.rb")

        # config/assets.js
        assets = <<~EXPECTED
          import * as assets from "hanami-assets";

          // Assets are managed by esbuild (https://esbuild.github.io), and can be
          // customized below.
          //
          // Learn more at https://hanakai.org/learn/hanami/assets/customization/.

          await assets.run({
            esbuildOptionsFn: (args, esbuildOptions) => {
              // Customize your `esbuildOptions` here.
              //
              // Use the `args.watch` boolean as a condition to apply different options
              // when running `hanami assets watch` vs `hanami assets compile`.

              return esbuildOptions;
            },
          });
        EXPECTED
        expect(fs.read("config/assets.js")).to eq(assets)
        expect(output).to include("create  config/assets.js")

        # config/settings.rb
        settings = <<~EXPECTED
          # frozen_string_literal: true

          module Bookshelf
            class Settings < Hanami::Settings
              # Define your app settings here, for example:
              #
              # setting :my_flag, default: false, constructor: Types::Params::Bool
            end
          end
        EXPECTED
        expect(fs.read("config/settings.rb")).to eq(settings)
        expect(output).to include("create  config/settings.rb")

        # config/routes.rb
        routes = <<~EXPECTED
          # frozen_string_literal: true

          module Bookshelf
            class Routes < Hanami::Routes
              # Add your routes here. See https://hanakai.org/learn/hanami/routing/ for details.
            end
          end
        EXPECTED
        expect(fs.read("config/routes.rb")).to eq(routes)
        expect(output).to include("create  config/routes.rb")

        # config/puma.rb
        puma = <<~EXPECTED
          # frozen_string_literal: true

          #
          # Environment and port
          #
          port ENV.fetch("HANAMI_PORT", 2300)
          environment ENV.fetch("HANAMI_ENV", "development")

          #
          # Threads within each Puma/Ruby process (aka worker)
          #

          # Configure the minimum and maximum number of threads to use to answer requests.
          max_threads_count = ENV.fetch("HANAMI_MAX_THREADS", 5)
          min_threads_count = ENV.fetch("HANAMI_MIN_THREADS") { max_threads_count }

          threads min_threads_count, max_threads_count

          #
          # Workers (aka Puma/Ruby processes)
          #

          puma_concurrency = Integer(ENV.fetch("HANAMI_WEB_CONCURRENCY", 0))
          puma_cluster_mode = puma_concurrency > 1

          # How many worker (Puma/Ruby) processes to run.
          # Typically this is set to the number of available cores.
          workers puma_concurrency

          #
          # Cluster mode (aka multiple workers)
          #

          if puma_cluster_mode
            # Code to run immediately before master process forks workers (once on boot).
            #
            # These hooks can block if necessary to wait for background operations unknown
            # to puma to finish before the process terminates. This can be used to close
            # any connections to remote servers (database, redis, …) that were opened when
            # preloading the code.
            before_fork do
              Hanami.shutdown
            end
          end
        EXPECTED
        expect(fs.read("config/puma.rb")).to eq(puma)
        expect(output).to include("create  config/puma.rb")

        # lib/tasks/.keep
        tasks_keep = <<~EXPECTED
        EXPECTED
        expect(fs.read("lib/tasks/.keep")).to eq(tasks_keep)
        expect(output).to include("create  lib/tasks/\n")

        # app/action.rb
        action = <<~EXPECTED
          # auto_register: false
          # frozen_string_literal: true

          require "hanami/action"
          require "dry/monads"

          module #{inflector.camelize(app)}
            class Action < Hanami::Action
              # Provide `Success` and `Failure` for pattern matching on operation results
              include Dry::Monads[:result]
            end
          end
        EXPECTED
        expect(fs.read("app/action.rb")).to eq(action)
        expect(output).to include("create  app/action.rb")
        expect(fs.read("app/actions/.keep")).to eq("")
        expect(output).to include("create  app/actions/\n")

        # app/view.rb
        view = <<~RUBY
          # auto_register: false
          # frozen_string_literal: true

          require "hanami/view"

          module #{inflector.camelize(app)}
            class View < Hanami::View
            end
          end
        RUBY
        expect(fs.read("app/view.rb")).to eq(view)
        expect(output).to include("create  app/view.rb")

        # app/views/helpers.rb
        helpers = <<~RUBY
          # auto_register: false
          # frozen_string_literal: true

          module #{inflector.camelize(app)}
            module Views
              module Helpers
                # Add your view helpers here
              end
            end
          end
        RUBY
        expect(fs.read("app/views/helpers.rb")).to eq(helpers)
        expect(output).to include("create  app/views/helpers.rb")

        # app/views/context.rb
        context_content = <<~RUBY
          # auto_register: false
          # frozen_string_literal: true

          module #{inflector.camelize(app)}
            module Views
              class Context < Hanami::View::Context
                # Define your view context here. See https://hanakai.org/learn/hanami/views/context/ for details.
              end
            end
          end
        RUBY
        expect(fs.read("app/views/context.rb")).to eq(context_content)
        expect(output).to include("create  app/views/context.rb")

        # app/templates/layouts/app.html.erb
        layout = <<~ERB
          <!DOCTYPE html>
          <html lang="en">
            <head>
              <meta charset="UTF-8">
              <meta name="viewport" content="width=device-width, initial-scale=1.0">
              <title>#{inflector.humanize(app)}</title>
              <%= favicon_tag %>
              <%= stylesheet_tag "app" %>
            </head>
            <body>
              <%= yield %>
              <%= javascript_tag "app" %>
            </body>
          </html>
        ERB
        expect(fs.read("app/templates/layouts/app.html.erb")).to eq(layout)
        expect(output).to include("create  app/templates/layouts/app.html.erb")

        # app/assets/js/app.js
        app_js = <<~EXPECTED
          import "../css/app.css";
        EXPECTED
        expect(fs.read("app/assets/js/app.js")).to eq(app_js)
        expect(output).to include("create  app/assets/js/app.js")

        # app/assets/css/app.css
        app_css = <<~EXPECTED
          body {
            background-color: #fff;
            color: #000;
            font-family: sans-serif;
          }
        EXPECTED
        expect(fs.read("app/assets/css/app.css")).to eq(app_css)
        expect(output).to include("create  app/assets/css/app.css")

        # app/assets/images/favicon.ico
        expect(fs.exist?("app/assets/images/favicon.ico")).to be(true)

        # app/db/relation.rb
        relation = <<~EXPECTED
          # frozen_string_literal: true

          require "hanami/db/relation"

          module #{inflector.camelize(app)}
            module DB
              class Relation < Hanami::DB::Relation
              end
            end
          end
        EXPECTED
        expect(fs.read("app/db/relation.rb")).to eq(relation)
        expect(output).to include("create  app/db/relation.rb")
        expect(fs.read("app/relations/.keep")).to eq("")
        expect(output).to include("create  app/relations/\n")

        # app/db/repo.rb
        repo = <<~EXPECTED
          # frozen_string_literal: true

          require "hanami/db/repo"

          module #{inflector.camelize(app)}
            module DB
              class Repo < Hanami::DB::Repo
              end
            end
          end
        EXPECTED
        expect(fs.read("app/db/repo.rb")).to eq(repo)
        expect(output).to include("create  app/db/repo.rb")
        expect(fs.read("app/repos/.keep")).to eq("")
        expect(output).to include("create  app/repos/\n")

        # app/db/struct.rb
        struct = <<~EXPECTED
          # frozen_string_literal: true

          require "hanami/db/struct"

          module #{inflector.camelize(app)}
            module DB
              class Struct < Hanami::DB::Struct
              end
            end
          end
        EXPECTED
        expect(fs.read("app/db/struct.rb")).to eq(struct)
        expect(output).to include("create  app/db/struct.rb")
        expect(fs.read("app/structs/.keep")).to eq("")
        expect(output).to include("create  app/structs/\n")

        seeds = <<~EXPECTED
          # This seeds file should create the database records required to run the app.
          #
          # The code should be idempotent so that it can be executed at any time.
          #
          # To load the seeds, run `hanami db seed`. Seeds are also loaded as part of `hanami db prepare`.

          # For example, if you have appropriate repos available:
          #
          #   category_repo = Hanami.app["repos.category_repo"]
          #   category_repo.create(title: "General")
          #
          # Alternatively, you can use relations directly:
          #
          #   categories = Hanami.app["relations.categories"]
          #   categories.insert(title: "General")
        EXPECTED
        expect(fs.read("config/db/seeds.rb")).to eq(seeds)
        expect(output).to include("create  config/db/seeds.rb")

        expect(fs.read("config/db/migrate/.keep")).to eq("")
        expect(output).to include("create  config/db/migrate/\n")

        expect(fs.read("db/.keep")).to eq("")
        expect(output).to include("create  db/\n")

        # lib/bookshelf/types.rb
        types = <<~EXPECTED
          # frozen_string_literal: true

          require "dry/types"

          module #{inflector.camelize(app)}
            Types = Dry.Types(default: :strict)

            module Types
              # Define your custom types here
            end
          end
        EXPECTED
        expect(fs.read("lib/#{app}/types.rb")).to eq(types)
        expect(output).to include("create  lib/bookshelf/types.rb")

        # public/ error pages
        expect(fs.read("public/404.html")).to include %(<title>The page you were looking for doesn’t exist (404)</title>)
        expect(fs.read("public/500.html")).to include %(<title>We’re sorry, but something went wrong (500)</title>)
      end
    end
  end

  context "without hanami-db" do
    let(:skip_db) { true }

    it "generates an app without hanami-db files" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install")
        .and_return(successful_system_call_result)

      expect(system_call).to receive(:call).with("npm", ["install"])

      subject.call(app: app, **kwargs)

      fs.chdir(app) do
        expect(fs.read("Gemfile")).to_not match(/hanami-db/)
        expect(fs.read("Gemfile")).to_not match(/rouge/)
        expect(fs.read(".env")).to_not include("DATABASE_URL")
        expect(fs.exist?("app/db/repo.rb")).to be(false)
        expect(fs.exist?("app/db/struct.rb")).to be(false)
        expect(fs.exist?("app/db/relation.rb")).to be(false)
        expect(fs.exist?("config/db/")).to be(false)
        expect(fs.read(".gitignore")).to_not include("db/*.sqlite")
        expect(fs.exist?("db/")).to be(false)

        # bin/setup
        bin_setup = <<~EXPECTED
          #!/usr/bin/env bash
          set -euo pipefail
          IFS=$'\\n\\t'

          # This script is a way to set up and keep your development environment updated
          # automatically. It is meant to be idempotent so that you can run it at any
          # time to get the same result. Add any new necessary setup steps to this file
          # as your application evolves.

          announce() {
            local bold='\\033[1m'
            local reset='\\033[0m'
            printf "${bold}${1}${reset}\\n"
          }

          announce "Running bundle install..."
          bundle check || bundle install

          announce "\\nRunning npm install..."
          npm install

          announce "\\n🌸 Setup complete!"
        EXPECTED
        expect(fs.read("bin/setup")).to eq(bin_setup)
        expect(fs.executable?("bin/setup")).to be(true)
        expect(output).to include("create  bin/setup")
      end
    end
  end

  context "without hanami-assets" do
    let(:skip_assets) { true }

    it "generates a new app without hanami-assets" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install")
        .and_return(successful_system_call_result)

      expect(system_call).not_to receive(:call).with("npm", ["install"])

      subject.call(app: app, **kwargs)

      expect(fs.directory?(app)).to be(true)

      fs.chdir(app) do
        # .gitignore
        gitignore = fs.read(".gitignore")
        expect(gitignore).to_not match(/public/)
        expect(gitignore).to_not match(/node_modules/)

        # Gemfile
        expect(fs.read("Gemfile")).to_not match(/hanami-assets/)

        # package.json
        expect(fs.exist?("package.json")).to be(false)

        # Procfile.dev
        expect(fs.read("Procfile.dev")).to_not match(/hanami assets watch/)

        # bin/setup
        expect(fs.read("bin/setup")).to_not match(/npm/)

        # config/assets.js
        expect(fs.exist?("config/assets.js")).to be(false)

        # app/templates/layouts/app.html.erb
        app_layout = fs.read("app/templates/layouts/app.html.erb")
        expect(app_layout).to_not match(/favicon/)
        expect(app_layout).to_not match(/css/)
        expect(app_layout).to_not match(/js/)

        # app/assets/js/app.js
        expect(fs.exist?("app/assets/js/app.js")).to be(false)

        # app/assets/css/app.css
        expect(fs.exist?("app/assets/css/app.css")).to be(false)

        # app/assets/images/favicon.ico
        expect(fs.exist?("app/assets/images/favicon.ico")).to be(false)
      end
    end
  end

  context "without hanami-view" do
    let(:skip_view) { true }

    it "generates a new app without hanami-view" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install")
        .and_return(successful_system_call_result)

      expect(system_call).to receive(:call).with("npm", ["install"])

      subject.call(app: app, **kwargs)

      fs.chdir(app) do
        expect(fs.read("Gemfile")).to_not match(/hanami-view/)
        expect(fs.exist?("app/view.rb")).to be(false)
        expect(fs.exist?("app/views")).to be(false)
        expect(fs.exist?("app/templates")).to be(false)
      end
    end
  end

  context "without hanami-mailer" do
    let(:skip_mailer) { true }

    it "generates a new app without hanami-mailer" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install")
        .and_return(successful_system_call_result)

      expect(system_call).to receive(:call).with("npm", ["install"])

      subject.call(app: app, **kwargs)

      fs.chdir(app) do
        expect(fs.read("Gemfile")).to_not match(/hanami-mailer/)
        expect(fs.exist?("app/mailer.rb")).to be(false)
        expect(fs.exist?("app/mailers")).to be(false)
      end
    end
  end

  it "respects plural app name" do
    app = "rubygems"

    expect(bundler).to receive(:install!)
      .and_return(true)

    expect(bundler).to receive(:exec)
      .with("hanami install")
      .and_return(successful_system_call_result)

    subject.call(app: app)

    expect(fs.directory?(app)).to be(true)

    fs.chdir(app) do
      # README.md
      readme = <<~EXPECTED
        # #{inflector.camelize(app)}

        🌸 Welcome to your Hanami app!

        ## Getting started

        - Set up the project with `bin/setup`
        - Run the server with `bin/dev`
        - Visit the app at [http://localhost:2300](http://localhost:2300)
        - Run the tests with `bundle exec rake`

        ## Useful links

        - [Hanami](https://hanakai.org/hanami)
        - [Hanami guides](https://hanakai.org/learn#hanami)
      EXPECTED
      expect(fs.read("README.md")).to eq(readme)

      # config/app.rb
      hanami_app = <<~EXPECTED
        # frozen_string_literal: true

        require "hanami"

        module #{inflector.camelize(app)}
          class App < Hanami::App
          end
        end
      EXPECTED
      expect(fs.read("config/app.rb")).to eq(hanami_app)
    end
  end

  context "with --name" do
    it "creates the app in the positional arg directory with the given name as module" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install")
        .and_return(successful_system_call_result)

      subject.call(app: "my_blog", name: "bookshelf")

      expect(fs.directory?("my_blog")).to be(true)

      fs.chdir("my_blog") do
        expect(fs.read("config/app.rb")).to include("module Bookshelf")
      end
    end

    it "raises PathAlreadyExistsError when the directory already exists" do
      fs.mkdir("my_blog")

      expect(bundler).to_not receive(:install!)
      expect(bundler).to_not receive(:exec)

      expect { subject.call(app: "my_blog", name: "bookshelf") }.to raise_error(
        Hanami::CLI::PathAlreadyExistsError,
        "Cannot create new Hanami app in an existing path: `my_blog'"
      )
    end
  end

  it "doesn't create app in existing folder" do
    fs.mkdir("bookshelf")

    expect(bundler).to_not receive(:install!)
    expect(bundler).to_not receive(:exec)

    expect { subject.call(app: app) }.to raise_error(Hanami::CLI::PathAlreadyExistsError)
  end

  it "leaves installing the gems that plugins add to `hanami install`" do
    expect(bundler).to receive(:install!)
      .once
      .and_return(true)

    # `hanami install` runs its own `bundle install` after plugins add their gems, so there is no
    # need for another one here
    expect(bundler).to receive(:exec)
      .with("hanami install")
      .once
      .and_return(successful_system_call_result)

    expect(bundler).to_not receive(:install)

    subject.call(app: app)

    expect(output).to include("  ✓ hanami install")
  end

  it "stops with the output of a failed hanami install below its step" do
    expect(bundler).to receive(:install!).and_return(true)

    expect(bundler).to receive(:exec)
      .with("hanami install")
      .and_return(Hanami::CLI::SystemCall::Result.new(exit_code: 1, stdout: "", stderr: "install broke\n"))

    expect { subject.call(app: app) }
      .to raise_error(Hanami::CLI::HanamiInstallError, "`hanami install` failed")

    expect(output).to include("  ✗ hanami install\n    install broke")
  end

  describe "--database" do
    before do
      allow(bundler).to receive(:install!)
        .at_least(1)
        .and_return(true)

      allow(bundler).to receive(:exec)
        .with("hanami install")
        .at_least(1)
        .and_return(successful_system_call_result)
    end

    describe "sqlite database" do
      it "generates app for --database=sqlite" do
        subject.call(app: app, database: "sqlite")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include("hanami-db")
          expect(fs.read("Gemfile")).to include("sqlite3")
          expect(fs.read(".env")).to include("DATABASE_URL=sqlite://db/#{app}.sqlite")
          expect(fs.read(".gitignore")).to include("db/*.sqlite*")
          expect(fs.exist?("db/.keep")).to be(true)
        end
      end

      it "generates app for --database=sqlite3" do
        subject.call(app: app, database: "sqlite3")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include("hanami-db")
          expect(fs.read("Gemfile")).to include("sqlite3")
          expect(fs.read(".env")).to include("DATABASE_URL=sqlite://db/#{app}.sqlite")
          expect(fs.read(".gitignore")).to include("db/*.sqlite*")
          expect(fs.exist?("db/.keep")).to be(true)
        end
      end
    end

    describe "postgres database" do
      it "generates app for --database=postgres" do
        subject.call(app: app, database: "postgres")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include("hanami-db")
          expect(fs.read("Gemfile")).to include("pg")
          expect(fs.read(".env")).to include("DATABASE_URL=postgres://localhost/#{app}")
          expect(fs.read(".gitignore")).to_not include("db/*.sqlite")
          expect(fs.exist?("db/")).to be(false)
        end
      end

      it "generates app for --database=postgresql" do
        subject.call(app: app, database: "postgresql")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include("hanami-db")
          expect(fs.read("Gemfile")).to include("pg")
          expect(fs.read(".env")).to include("DATABASE_URL=postgres://localhost/#{app}")
          expect(fs.read(".gitignore")).to_not include("db/*.sqlite")
          expect(fs.exist?("db/")).to be(false)
        end
      end

      it "generates app for --database=pg" do
        subject.call(app: app, database: "pg")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include("hanami-db")
          expect(fs.read("Gemfile")).to include("pg")
          expect(fs.read(".env")).to include("DATABASE_URL=postgres://localhost/#{app}")
          expect(fs.read(".gitignore")).to_not include("db/*.sqlite")
          expect(fs.exist?("db/")).to be(false)
        end
      end
    end

    describe "mysql database" do
      it "generates app for --database=mysql" do
        subject.call(app: app, database: "mysql")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include("hanami-db")
          expect(fs.read("Gemfile")).to include("mysql2")
          expect(fs.read(".env")).to include("DATABASE_URL=mysql2://root@localhost/#{app}")
          expect(fs.read(".gitignore")).to_not include("db/*.sqlite")
          expect(fs.exist?("db/")).to be(false)
        end
      end

      it "generates app for --database=mysql2" do
        subject.call(app: app, database: "mysql2")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include("hanami-db")
          expect(fs.read("Gemfile")).to include("mysql2")
          expect(fs.read(".env")).to include("DATABASE_URL=mysql2://root@localhost/#{app}")
          expect(fs.read(".gitignore")).to_not include("db/*.sqlite")
          expect(fs.exist?("db/")).to be(false)
        end
      end
    end

    describe "on JRuby" do
      before do
        stub_const("Hanami::CLI::Generators::Context::RUBY_ENGINE", "jruby")
      end

      it "generates app with JDBC gem and URL for --database=sqlite" do
        subject.call(app: app, database: "sqlite")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include(%(gem "jdbc-sqlite3"))
          expect(fs.read("Gemfile")).to_not include(%(gem "sqlite3"))
          expect(fs.read(".env")).to include("DATABASE_URL=jdbc:sqlite:db/#{app}.sqlite\n")
          expect(fs.read(".gitignore")).to include("db/*.sqlite*")
          expect(fs.exist?("db/.keep")).to be(true)
        end
      end

      it "generates app with JDBC gem and URL for --database=postgres" do
        subject.call(app: app, database: "postgres")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include(%(gem "jdbc-postgres"))
          expect(fs.read("Gemfile")).to_not include(%(gem "pg"))
          expect(fs.read(".env")).to include("DATABASE_URL=jdbc:postgresql://localhost/#{app}\n")
        end
      end

      it "generates app with JDBC gem and URL for --database=mysql" do
        subject.call(app: app, database: "mysql")

        fs.chdir(app) do
          expect(fs.read("Gemfile")).to include(%(gem "jdbc-mysql"))
          expect(fs.read("Gemfile")).to_not include(%(gem "mysql2"))
          expect(fs.read(".env")).to include("DATABASE_URL=jdbc:mysql://localhost/#{app}?user=root\n")
        end
      end

      it "generates puma config without workers" do
        subject.call(app: app)

        puma = <<~EXPECTED
          # frozen_string_literal: true

          #
          # Environment and port
          #
          port ENV.fetch("HANAMI_PORT", 2300)
          environment ENV.fetch("HANAMI_ENV", "development")

          #
          # Threads within each Puma/Ruby process (aka worker)
          #

          # Configure the minimum and maximum number of threads to use to answer requests.
          max_threads_count = ENV.fetch("HANAMI_MAX_THREADS", 5)
          min_threads_count = ENV.fetch("HANAMI_MIN_THREADS") { max_threads_count }

          threads min_threads_count, max_threads_count

          # Puma runs a single process on JRuby, since JRuby can't fork workers. JRuby threads run in
          # parallel, so to handle more requests, raise HANAMI_MAX_THREADS instead.
        EXPECTED

        expect(fs.read("#{app}/config/puma.rb")).to eq(puma)
      end
    end

    it "doesn't generate for unsupported database" do
      expect {
        subject.call(app: app, database: "foodb")
      }.to raise_error(
        Hanami::CLI::DatabaseNotSupportedError
      ).with_message(
        "`foodb' is not a supported database. Supported databases are: sqlite, postgres, mysql"
      )
    end
  end

  describe "--template-engine" do
    before do
      allow(bundler).to receive(:install!)
        .at_least(1)
        .and_return(true)

      allow(bundler).to receive(:exec)
        .with("hanami install")
        .at_least(1)
        .and_return(successful_system_call_result)
    end

    it "generates app with erb template engine by default" do
      subject.call(app:, **kwargs)

      fs.chdir(app) do
        expect(fs.read("config/app.rb")).to_not include("default_template_engine")

        expect(fs.exist?("app/templates/layouts/app.html.erb")).to be(true)
        expect(fs.read("app/templates/layouts/app.html.erb")).to include("<!DOCTYPE html>")
      end
    end

    it "generates app with haml template engine" do
      subject.call(app:, **kwargs.merge(template_engine: "haml"))

      fs.chdir(app) do
        expect(fs.read("config/app.rb")).to include('config.views.default_template_engine = "haml"')

        expect(fs.exist?("app/templates/layouts/app.html.haml")).to be(true)
        expect(fs.read("app/templates/layouts/app.html.haml")).to include("!!!")

        expect(fs.read("Gemfile")).to include("gem \"haml\"")
      end
    end

    it "generates app with slim template engine" do
      subject.call(app:, **kwargs.merge(template_engine: "slim"))

      fs.chdir(app) do
        expect(fs.read("config/app.rb")).to include('config.views.default_template_engine = "slim"')

        expect(fs.exist?("app/templates/layouts/app.html.slim")).to be(true)
        expect(fs.read("app/templates/layouts/app.html.slim")).to include("doctype html")

        expect(fs.read("Gemfile")).to include("gem \"slim\"")
      end
    end

    it "ignores the option when --skip-view is passed" do
      subject.call(app:, **kwargs.merge(template_engine: "haml", skip_view: true))

      fs.chdir(app) do
        expect(fs.read("config/app.rb")).to_not include("default_template_engine")
        expect(fs.read("Gemfile")).to_not include("gem \"haml\"")
      end
    end
  end

  describe "--test" do
    before do
      allow(bundler).to receive(:install!)
        .at_least(1)
        .and_return(true)

      allow(bundler).to receive(:exec)
        .with("hanami install")
        .at_least(1)
        .and_return(successful_system_call_result)
    end

    it "defaults to rspec" do
      subject.call(app:, **kwargs)

      fs.chdir(app) do
        expect(fs.read("Gemfile")).to include('gem "hanami-rspec"')
        expect(fs.read("Gemfile")).to_not include('gem "hanami-minitest"')
      end
    end

    it "generates app for --test=rspec" do
      subject.call(app:, **kwargs.merge(test: "rspec"))

      fs.chdir(app) do
        expect(fs.read("Gemfile")).to include('gem "hanami-rspec"')
        expect(fs.read("Gemfile")).to_not include('gem "hanami-minitest"')
      end
    end

    it "generates app for --test=minitest" do
      subject.call(app:, **kwargs.merge(test: "minitest"))

      fs.chdir(app) do
        expect(fs.read("Gemfile")).to include('gem "hanami-minitest"')
        expect(fs.read("Gemfile")).to_not include('gem "hanami-rspec"')
      end
    end
  end

  it "installs binstubs for hanami and rake" do
    expect(bundler).to receive(:install!)
      .and_return(true)

    expect(bundler).to receive(:exec)
      .with("hanami install")
      .and_return(successful_system_call_result)

    expect(bundler).to receive(:bundle)
      .with("binstubs hanami-cli rake")
      .and_return(successful_system_call_result)

    subject.call(app: app, **kwargs)

    expect(fs.directory?(app)).to be(true)
    expect(output).to include("  ✓ bundle binstubs hanami-cli rake")
  end

  it "prints the output of a failed npm install, continues, then ends with a warning and exits with 1" do
    expect(bundler).to receive(:install!)
      .and_return(true)

    expect(bundler).to receive(:exec)
      .with("hanami install")
      .and_return(successful_system_call_result)

    expect(system_call).to receive(:call).with("npm", ["install"])
      .and_return(Hanami::CLI::SystemCall::Result.new(exit_code: 1, stdout: "", stderr: "npm broke\n"))

    exit_code = catch(:exit) { subject.call(app: app, **kwargs) }

    expect(exit_code).to eq 1
    expect(output).to include("  ✗ npm install\n    npm broke\n")
    expect(output).to include("  ✓ hanami install")
    expect(output).to include("  ✓ git init")
    expect(output).to include(
      "⚠️ Your new Hanami app is created, but some steps failed. Review the errors above.\n" \
      "\n" \
      "Start your app\n" \
      "  $ cd #{app}\n" \
      "  $ bin/setup\n" \
      "  $ bin/dev\n"
    )
    expect(output).to_not include("ready")
  end

  it "ends with a warning and exits with 1 when git init fails" do
    allow(bundler).to receive(:install!).and_return(true)
    allow(bundler).to receive(:exec).and_return(successful_system_call_result)

    expect(system_call).to receive(:call).with("git", ["init"])
      .and_return(Hanami::CLI::SystemCall::Result.new(exit_code: 1, stdout: "", stderr: "git broke\n"))

    exit_code = catch(:exit) { subject.call(app: app, **kwargs) }

    expect(exit_code).to eq 1
    expect(output).to include("  ✗ git init\n    git broke\n")
    expect(output).to include("some steps failed")
  end

  it "ends with the ready summary and does not exit when every step succeeds" do
    allow(bundler).to receive(:install!).and_return(true)
    allow(bundler).to receive(:exec).and_return(successful_system_call_result)

    expect { subject.call(app: app, **kwargs) }.to_not throw_symbol

    # The title has no time after it
    expect(output).to include("🌸 Your new Hanami app is ready!\n")
    expect(output).to end_with(
      "Visit your app at http://localhost:2300\n" \
      "\n" \
      "Learn more and say hi at https://hanakai.org"
    )
    expect(output).to_not include("some steps failed")
  end

  it "prints the output of a failed bundle install below its step, and stops" do
    expect(bundler).to receive(:install)
      .and_return(Hanami::CLI::SystemCall::Result.new(exit_code: 1, stdout: "", stderr: "Could not find gem 'nope'.\n"))

    expect(bundler).to_not receive(:exec)

    expect { subject.call(app: app, **kwargs) }
      .to raise_error(Hanami::CLI::BundleInstallError, "`bundle install` failed")

    expect(output).to include("  ✗ bundle install\n    Could not find gem 'nope'.")
    expect(output).to_not include("ready")
  end

  it "initializes a git repository" do
    expect(bundler).to receive(:install!)
      .and_return(true)

    expect(bundler).to receive(:exec)
      .with("hanami install")
      .and_return(successful_system_call_result)

    expect(system_call).to receive(:call).with("npm", ["install"])

    expect(system_call).to receive(:call).with("git", ["init"])
      .and_return(successful_system_call_result)

    expect(bundler).to receive(:bundle).with("binstubs hanami-cli rake")

    subject.call(app: app, **kwargs)

    expect(fs.directory?(app)).to be(true)
    expect(output).to include("  ✓ git init")
  end

  it "prints the install commands in the next steps, when skipping install" do
    expect(bundler).to_not receive(:install!)
    expect(bundler).to_not receive(:exec)
    expect(system_call).to_not receive(:call)

    subject.call(app: "my_blog", name: "bookshelf", skip_install: true)

    expect(output).to_not include("Installing")
    expect(output).to include(
      "🌸 Your new Hanami app is ready to install!\n" \
      "\n" \
      "Start your app\n" \
      "  $ cd my_blog\n" \
      "  $ bundle install\n" \
      "  $ bundle exec hanami install\n" \
      "  $ bundle binstubs hanami-cli rake\n" \
      "  $ git init\n" \
      "  $ bin/setup\n" \
      "  $ bin/dev\n"
    )
  end

  it "leaves out git init from the next steps, when skipping install and git" do
    subject.call(app: "my_blog", name: "bookshelf", skip_install: true, skip_git: true)

    expect(output).to include(
      "  $ bundle binstubs hanami-cli rake\n" \
      "  $ bin/setup\n"
    )
    expect(output).to_not include("git init")
  end

  context "without git" do
    let(:skip_git) { true }

    it "generates a new app without initializing a git repository" do
      expect(bundler).to receive(:install!)
        .and_return(true)

      expect(bundler).to receive(:exec)
        .with("hanami install")
        .and_return(successful_system_call_result)

      expect(system_call).to receive(:call).with("npm", ["install"])

      expect(system_call).to_not receive(:call).with("git", ["init"])

      subject.call(app: app, **kwargs)

      expect(fs.directory?(app)).to be(true)
      expect(output).to_not include("git init")

      fs.chdir(app) do
        expect(fs.exist?(".gitignore")).to be(false)
      end
    end
  end
end
