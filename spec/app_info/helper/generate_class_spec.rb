# frozen_string_literal: true

describe AppInfo::Helper::GenerateClass do
  let(:klass) do
    Class.new do
      include AppInfo::Helper::GenerateClass

      def initialize(value)
        @value = value
        define_instance_method('string', 'hello')
      end
    end
  end

  describe '#define_instance_method' do
    context 'with a normal method name' do
      subject { klass.new('x') }

      it 'defines the accessor method' do
        expect(subject.respond_to?(:string)).to be true
        expect(subject.string).to eq('hello')
      end
    end

    context 'with a reserved Ruby method name' do
      # Regression: resource type named "initialize" in an AAB must NOT
      # clobber the class-level initialize, causing ArgumentError on the
      # next instantiation (CVE-class: process-wide DoS / metadata loss).
      RESERVED_NAMES = %w[initialize freeze dup clone class object_id send].freeze

      RESERVED_NAMES.each do |reserved|
        it "silently ignores the reserved name '#{reserved}'" do
          instance = klass.new('initial')

          # define_instance_method with a reserved name must not raise
          expect { instance.define_instance_method(reserved, 'evil') }.not_to raise_error

          # The class must still be instantiable with its real initialize
          expect { klass.new('after') }.not_to raise_error
        end
      end

      it 'does not corrupt initialize arity after a reserved-name write' do
        expect(klass.instance_method(:initialize).arity).to eq(1)
        instance = klass.new('x')
        instance.define_instance_method('initialize', 'hijack')
        expect(klass.instance_method(:initialize).arity).to eq(1),
          'initialize arity was clobbered by define_instance_method'
        expect { klass.new('after') }.not_to raise_error
      end
    end
  end

  describe 'Resources::Package cross-request safety' do
    # End-to-end regression: simulates two sequential AAB parses in the same
    # Ruby process, where the first package declares a type named "initialize".
    it 'survives a poison package followed by a normal package' do
      def build_package(type_names)
        Aapt::Pb::Package.new(
          package_name: 'com.example.test',
          type: type_names.map { |n| Aapt::Pb::Type.new(name: n, entry: []) }
        )
      end

      poison_doc = build_package(['initialize'])
      expect { AppInfo::Protobuf::Resources::Package.new(poison_doc) }.not_to raise_error

      normal_doc = build_package(['string', 'drawable'])
      expect { AppInfo::Protobuf::Resources::Package.new(normal_doc) }.not_to raise_error,
        'ArgumentError: initialize was clobbered by the poison package'
    end
  end
end
