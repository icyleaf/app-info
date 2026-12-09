# frozen_string_literal: true

module AppInfo::Helper
  module GenerateClass
    def create_class(klass_name, parent_class, namespace:)
      klass = Class.new(parent_class) do
        yield if block_given?
      end

      name = namespace.to_s.empty? ? klass_name : "#{namespace}::#{klass_name}"
      if Object.const_get(namespace).const_defined?(klass_name)
        Object.const_get(namespace).const_get(klass_name)
      elsif Object.const_defined?(name)
        Object.const_get(name)
      else
        Object.const_get(namespace).const_set(klass_name, klass)
      end
    end

    # Names that must never be overwritten by resource-type accessors.
    # Redefining any of these on the class would corrupt every subsequent
    # instantiation in the same process (e.g. a resource type named
    # "initialize" would replace Package#initialize with a zero-arity method,
    # causing ArgumentError on the next Package.new call).
    RESERVED_METHOD_NAMES = (
      Object.instance_methods +
      Object.private_instance_methods
    ).map(&:to_s).freeze

    def define_instance_method(key, value)
      return if RESERVED_METHOD_NAMES.include?(key.to_s)

      ivar = :"@#{key}"
      instance_variable_set(ivar, value)
      method_sym = key.to_sym
      self.class.define_method(method_sym) { instance_variable_get(ivar) }
    end
  end
end
