# frozen_string_literal: true

require "dry/inflector"
require_relative "../../errors"

module Hanami
  module CLI
    module Commands
      module Gem
        # @api private
        class New < Command
          FORBIDDEN_APP_NAMES = %w[app slice].freeze

          HEAD_DEFAULT = false
          GEM_SOURCE_DEFAULT = "rubygems.org"

          SKIP_INSTALL_DEFAULT = false
          SKIP_ASSETS_DEFAULT = false
          SKIP_DB_DEFAULT = false
          SKIP_VIEW_DEFAULT = false
          SKIP_MAILER_DEFAULT = false
          SKIP_GIT_DEFAULT = false

          DATABASE_SQLITE = "sqlite"
          DATABASE_POSTGRES = "postgres"
          DATABASE_MYSQL = "mysql"
          SUPPORTED_DATABASES = [DATABASE_SQLITE, DATABASE_POSTGRES, DATABASE_MYSQL].freeze

          TEMPLATE_ENGINE_DEFAULT = "erb"

          TEST_FRAMEWORK_DEFAULT = "rspec"
          TEST_FRAMEWORK_RSPEC = "rspec"
          TEST_FRAMEWORK_MINITEST = "minitest"

          desc "Generate a new Hanami app"

          argument :app, required: true, desc: "App name"

          option :head, type: :flag, required: false,
            default: HEAD_DEFAULT,
            desc: "Use Hanami HEAD version (from GitHub `main` branches)"

          option :gem_source, required: true,
            default: GEM_SOURCE_DEFAULT,
            desc: "Where to source Ruby gems from"

          option :skip_install, type: :flag, required: false,
            default: SKIP_INSTALL_DEFAULT,
            desc: "Skip app installation (gems, npm packages, Hanami plugins, binstubs, git init)"

          option :skip_assets, type: :flag, required: false,
            default: SKIP_ASSETS_DEFAULT,
            desc: "Skip including hanami-assets"

          option :skip_db, type: :flag, required: false,
            default: SKIP_DB_DEFAULT,
            desc: "Skip including hanami-db"

          option :skip_view, type: :flag, required: false,
            default: SKIP_VIEW_DEFAULT,
            desc: "Skip including hanami-view"

          option :skip_mailer, type: :flag, required: false,
            default: SKIP_MAILER_DEFAULT,
            desc: "Skip including hanami-mailer"

          option :skip_git, type: :flag, required: false,
            default: SKIP_GIT_DEFAULT,
            desc: "Skip git repository initialization (and `.gitignore' generation)"

          option :database, type: :string, required: false,
            default: DATABASE_SQLITE,
            desc: "Database adapter (supported: sqlite, mysql, postgres)"

          option :name, type: :string, required: false,
            desc: "App name to use for the module namespace"

          option :template_engine, type: :string, required: false,
            values: %w[erb haml slim],
            default: TEMPLATE_ENGINE_DEFAULT,
            desc: "Default template engine to use with generators"

          option :test, type: :string, required: false,
            values: %w[rspec minitest],
            default: TEST_FRAMEWORK_DEFAULT,
            desc: "Test framework (supported: rspec, minitest)"

          # rubocop:disable Layout/LineLength
          example "bookshelf",                                    "Generate a new Hanami app in `bookshelf/' directory, using `Bookshelf' namespace"
          example "bookshelf --head",                             "Generate a new Hanami app, using Hanami HEAD version from GitHub `main' branches"
          example "bookshelf --gem-source=gem.coop",              "Generate a new Hanami app, using https://gem.coop as Ruby gem source"
          example "bookshelf --skip-install",                     "Generate a new Hanami app, but it skips Hanami installation"
          example "bookshelf --skip-assets",                      "Generate a new Hanami app without hanami-assets"
          example "bookshelf --skip-db",                          "Generate a new Hanami app without hanami-db"
          example "bookshelf --skip-view",                        "Generate a new Hanami app without hanami-view"
          example "bookshelf --skip-mailer",                      "Generate a new Hanami app without hanami-mailer"
          example "bookshelf --skip-git",                         "Generate a new Hanami app without git repository initialization"
          example "bookshelf --database={sqlite|postgres|mysql}", "Generate a new Hanami app with a specified database (default: sqlite)"
          example "bookshelf --template-engine={erb|haml|slim}",  "Generate a new Hanami app which will use HAML for templates by default (default: erb)"
          example "bookshelf --test={rspec|minitest}",            "Generate a new Hanami app with specified test framework (default: rspec)"
          example "my_bookshelf --name=bookshelf",                "Generate a new Hanami app in `my_bookshelf/' directory, using `Bookshelf' namespace"
          # rubocop:enable Layout/LineLength

          def initialize(
            bundler: CLI::Bundler.new(fs:),
            generator: Generators::Gem::App.new(fs:, inflector:),
            system_call: SystemCall.new
          )
            @bundler = bundler
            @generator = generator
            @system_call = system_call
          end

          # rubocop:disable Metrics/AbcSize, Metrics/PerceivedComplexity

          def call(
            app:,
            head: HEAD_DEFAULT,
            gem_source: GEM_SOURCE_DEFAULT,
            skip_install: SKIP_INSTALL_DEFAULT,
            skip_assets: SKIP_ASSETS_DEFAULT,
            skip_db: SKIP_DB_DEFAULT,
            skip_view: SKIP_VIEW_DEFAULT,
            skip_mailer: SKIP_MAILER_DEFAULT,
            skip_git: SKIP_GIT_DEFAULT,
            database: nil,
            name: nil,
            template_engine: TEMPLATE_ENGINE_DEFAULT,
            test: TEST_FRAMEWORK_DEFAULT
          )
            # Remove non-alphanumeric characters from either end of the given name, so that "foo-",
            # "_foo" and "foo/" all create a "foo" app, to give us a workable app namespace. Collapse
            # repeated non-alphanumeric characters within the name, so "foo--bar" creates "foo-bar".
            given_app = app
            app = app
              .gsub(/\A[^[:alnum:]]+|[^[:alnum:]]+\z/, "")
              .gsub(/[^[:alnum:]]{2,}/) { _1[0] }
            raise ForbiddenAppNameError.new(given_app) if app.empty?

            directory = app.gsub(/[^-]+/) { inflector.underscore(_1) }
            app = inflector.underscore(name || app)

            raise PathAlreadyExistsError.new(directory) if fs.exist?(directory)
            raise ForbiddenAppNameError.new(app) if FORBIDDEN_APP_NAMES.include?(app)

            normalized_database ||= normalize_database(database)

            installed_cleanly = false

            puts Styles::PLAIN["Creating your new Hanami app in "] + Styles::EMPHASIS["#{directory}/"]
            fs.mkdir(directory, report: false)

            heading("Generating files")
            fs.chdir(directory) do
              context = Generators::Context.new(
                inflector,
                app,
                head:,
                gem_source:,
                skip_assets:,
                skip_db:,
                skip_view:,
                skip_mailer:,
                skip_git:,
                database: normalized_database,
                template_engine:,
                test_framework: test
              )
              generator.call(app, context: context) do
                installed_cleanly = install(head:, skip_assets:, skip_git:) unless skip_install
              end
            end

            if skip_install || installed_cleanly
              print_next_steps(directory, installed: !skip_install, skip_git:)
            else
              print_next_steps_after_failure(directory)
              throw :exit, 1
            end
          end
          # rubocop:enable Metrics/AbcSize, Metrics/PerceivedComplexity

          private

          attr_reader :bundler
          attr_reader :generator
          attr_reader :system_call

          def normalize_database(database)
            case database
            when nil, "sqlite", "sqlite3"
              DATABASE_SQLITE
            when "mysql", "mysql2"
              DATABASE_MYSQL
            when "postgres", "postgresql", "pg"
              DATABASE_POSTGRES
            else
              raise DatabaseNotSupportedError.new(database, SUPPORTED_DATABASES)
            end
          end

          # Installs the new app's gems and npm packages, runs `hanami install`, and initializes git.
          #
          # A failed `bundle install` or `hanami install` raises an error, since nothing after it can
          # work. The other steps can fail without stopping the steps after them.
          #
          # When you change these steps, also change the commands for `--skip-install` in
          # {#print_next_steps}.
          #
          # @return [Boolean] whether every step succeeded
          def install(head:, skip_assets:, skip_git:)
            heading("Installing")

            results = []
            results << step("bundle install") { bundler.install! }
            results << step("npm install") { system_call.call("npm", ["install"]) } unless skip_assets
            results << step("hanami install") { run_install_command!(head:) }
            results << step("bundle binstubs hanami-cli rake") { install_binstubs! }
            results << step("git init") { system_call.call("git", ["init"]) } unless skip_git

            results.all? { |result| step_succeeded?(result) }
          end

          # Runs `hanami install`, which installs any gems that plugins add to the Gemfile in their
          # `before "install"` hooks (such as test gems from hanami-rspec or hanami-minitest).
          def run_install_command!(head:)
            head_flag = head ? " --head" : ""
            bundler.exec("hanami install#{head_flag}").tap do |result|
              raise HanamiInstallError.new(result.stderr) unless result.successful?
            end
          end

          def install_binstubs!
            bundler.bundle("binstubs hanami-cli rake")
          end

          # Prints a heading for the output that follows it. The blank line above sets it apart from
          # the output before it.
          def heading(text)
            puts
            puts Styles::EMPHASIS[text]
          end

          # Prints the commands to start working on the app. These match the "Getting started" steps
          # in the app's README.
          #
          # When the app is not `installed` (with `--skip-install`), the commands begin with the
          # install steps that we skipped. Keep these in sync with the steps in {#install}. We leave
          # out `npm install`, since `bin/setup` runs it.
          #
          # This leaves out the total time taken, so nothing distracts from the title. Each install
          # step shows its own time.
          def print_next_steps(directory, installed:, skip_git:)
            title = installed ? "🌸 Your new Hanami app is ready!" : "🌸 Your new Hanami app is ready to install!"

            commands = ["cd #{directory}"]
            unless installed
              commands += ["bundle install", "bundle exec hanami install", "bundle binstubs hanami-cli rake"]
              commands << "git init" unless skip_git
            end
            commands += ["bin/setup", "bin/dev"]

            puts
            puts Styles::ACCENT[title]
            puts
            print_commands(commands)
            puts
            puts Styles::PLAIN["Visit your app at "] + Styles::LINK["http://localhost:2300"]
            puts
            print_site_link
          end

          # Prints the commands to start working on the app, after some install steps failed.
          #
          # The errors from the failed steps are already printed above, so we point the user back to
          # them.
          def print_next_steps_after_failure(directory)
            puts
            puts Styles::WARNING["⚠️ Your new Hanami app is created, but some steps failed. Review the errors above."]
            puts
            print_commands(["cd #{directory}", "bin/setup", "bin/dev"])
            puts
            print_site_link
          end

          # Prints the commands for the user to run next, indented below a "Start your app" header.
          #
          # Each command follows a dimmed `$` prompt, to show it is a shell command without drawing
          # attention away from the command itself.
          def print_commands(commands)
            puts Styles::EMPHASIS["Start your app"]
            commands.each { |command| puts Styles::MUTED["  $ "] + command }
          end

          # Prints a link to the Hanakai site, for learning more and meeting the community. This is a
          # sentence, like the "Visit your app at" line above it.
          #
          # It is dimmed, as a quiet footer, so it does not compete with the commands and the app's
          # URL above it.
          def print_site_link
            puts Styles::MUTED["Learn more and say hi at https://hanakai.org"]
          end
        end
      end
    end
  end
end
