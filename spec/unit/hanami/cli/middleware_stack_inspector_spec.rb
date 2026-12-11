# frozen_string_literal: true

RSpec.describe Hanami::CLI::MiddlewareStackInspector do
  # The middleware by path, as `[path, middleware]` pairs, like the router gives.
  let(:stack) { Hash.new { |hash, path| hash[path] = [] } }

  describe "#inspect" do
    it "indents from the longest path" do
      stack["/"] << [proc {}, []]
      stack["/a/really/really/long/path"] << [proc {}, []]

      inspected = described_class.new(stack: stack).inspect

      expect(inspected).to eq <<~RESULT
        /                             Proc (instance)
        /a/really/really/long/path    Proc (instance)
      RESULT
    end

    it "can include inspected arguments" do
      stack["/"] << [proc {}, ["foo"]]

      inspected = described_class.new(stack: stack).inspect(include_arguments: true)

      expect(inspected).to eq <<~RESULT
        /    Proc (instance) args: ["foo"]
      RESULT
    end

    context "when middleware is a class" do
      it "includes its name when it's named" do
        stack["/"] << [proc {}, []]

        expect(described_class.new(stack: stack).inspect).to include("Proc")
      end

      it "includes (class) when is anonymous" do
        stack["/"] << [Class.new, []]

        expect(described_class.new(stack: stack).inspect).to include("(class)")
      end
    end

    context "when middleware is a module" do
      it "includes its name when it's named" do
        Foo = Module.new
        stack["/"] << [Foo, []]

        expect(described_class.new(stack: stack).inspect).to include("Foo")
      ensure
        Object.send(:remove_const, :Foo)
      end

      it "includes (module) when is anonymous" do
        stack["/"] << [Module.new, []]

        expect(described_class.new(stack: stack).inspect).to include("(module)")
      end
    end

    context "when middleware is an instance" do
      it "includes its class name" do
        stack["/"] << [proc {}, []]

        expect(described_class.new(stack: stack).inspect).to include("Proc")
      end

      it "includes (instance)" do
        stack["/"] << [proc {}, []]

        expect(described_class.new(stack: stack).inspect).to include("(instance)")
      end
    end
  end
end
