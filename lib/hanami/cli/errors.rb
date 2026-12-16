# frozen_string_literal: true

module Hanami
  module CLI
    # This is a `Dry::CLI::ExitError`, so the CLI prints its message to stderr and exits with 1.
    #
    # The CLI prints the message after a styled `Error:` label, like dry-cli's own input errors.
    # {#message} stays plain, without the label.
    #
    # @since 0.1.0
    # @api public
    class Error < Dry::CLI::ExitError
      def initialize(message = self.class.name, exit_code: 1)
        super
      end

      # Returns the message as the CLI prints it to stderr, after a styled `Error:` label.
      #
      # @return [Dry::CLI::Style::Text]
      #
      # @api public
      def styled_message
        Styles::FAILURE["Error:"] + " " + super
      end
    end

    # @since 2.0.0
    # @api public
    class NotImplementedError < Error
    end

    # Raised when a system command fails. The message includes the command's output (usually its
    # stderr), so the user can see what went wrong.
    #
    # When raised inside {Command#step}, the step prints the output below its failure line instead,
    # and raises the error again with only its {#summary} as the message.
    #
    # @api private
    class CommandFailedError < Error
      # @return [String] the command that failed
      attr_reader :command

      # @return [String] the command's output
      attr_reader :output

      def initialize(command, output)
        @command = command
        @output = output.to_s

        message = summary
        message += "\n\n#{@output.chomp}" unless @output.strip.empty?
        super(message)
      end

      # Returns a short message like "`bundle install` failed", without the command's output.
      #
      # @return [String]
      def summary
        "`#{command}` failed"
      end
    end

    # @since 2.0.0
    # @api public
    class BundleInstallError < CommandFailedError
      def initialize(output)
        super("bundle install", output)
      end
    end

    # @since 2.0.0
    # @api public
    class HanamiInstallError < CommandFailedError
      def initialize(output)
        super("hanami install", output)
      end
    end

    # @since 2.1.0
    # @api public
    class HanamiExecError < CommandFailedError
      def initialize(cmd, output)
        super("bundle exec hanami #{cmd}", output)
      end
    end

    # @since 2.0.0
    # @api public
    class PathAlreadyExistsError < Error
      def initialize(path)
        super("Cannot create new Hanami app in an existing path: `#{path}'")
      end
    end

    # Raised when a file to be generated already exists.
    #
    # @api public
    class FileAlreadyExistsError < Error
      ERROR_MESSAGE = <<~ERROR.chomp
        The file `%{file_path}` could not be generated because it already exists.
      ERROR

      def initialize(file_path)
        super(ERROR_MESSAGE % {file_path:})
      end
    end

    # @api public
    class ForbiddenAppNameError < Error
      def initialize(name)
        super("Cannot create new Hanami app with the name: `#{name}'")
      end
    end

    # @since 2.0.0
    # @api public
    class MissingSliceError < Error
      def initialize(slice)
        super("slice `#{slice}' is missing, please generate with `hanami generate slice #{slice}'")
      end
    end

    # @since 2.0.0
    # @api public
    class InvalidURLError < Error
      def initialize(url)
        super("invalid URL: `#{url}'")
      end
    end

    # @since 2.0.0
    # @api public
    class InvalidURLPrefixError < Error
      def initialize(url)
        super("invalid URL prefix: `#{url}'")
      end
    end

    # @since 2.0.0
    # @api public
    class InvalidActionNameError < Error
      def initialize(name)
        super("cannot parse action name: `#{name}'\n\texample: `hanami generate action users.show'")
      end
    end

    # @since 2.0.0
    # @api public
    class UnknownHTTPMethodError < Error
      def initialize(name)
        super("unknown HTTP method: `#{name}'")
      end
    end

    # rubocop:disable Layout/LineLength
    # @since 2.2.0
    # @api public
    class DatabaseNotSupportedError < Error
      def initialize(invalid_database, supported_databases)
        super("`#{invalid_database}' is not a supported database. Supported databases are: #{supported_databases.join(', ')}")
      end
    end
    # rubocop:enable Layout/LineLength

    # @since 2.2.0
    # @api public
    class DatabaseExistenceCheckError < Error
      def initialize(original_message)
        super("Could not check if the database exists. Error message:\n#{original_message}")
      end
    end

    # @since 2.2.0
    # @api public
    class ConflictingOptionsError < Error
      def initialize(option1, option2)
        super("`#{option1}' and `#{option2}' cannot be used together")
      end
    end

    # @since 2.2.0
    # @api public
    class InvalidMigrationNameError < Error
      def initialize(name)
        super(<<~TEXT)
          Invalid migration name: #{name}

          Name must contain only letters, numbers, and underscores.
        TEXT
      end
    end
  end
end
