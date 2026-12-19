# frozen_string_literal: true

module CanCan
  # A readable form of a rule, as it is written in the ability. Used by `Ability#explain`.
  module RuleExplanation
    # The file and line where the rule was defined with `can` or `cannot`.
    attr_accessor :defined_at

    def explanation
      parts = [rule_head, *explained_details]
      text = parts.join(', ')
      text += ' do ... end' if @block
      text += " (#{@defined_at})" if @defined_at
      text
    end

    private

    def rule_head
      "#{@base_behavior ? 'can' : 'cannot'} #{@actions.map(&:inspect).join(', ')}"
    end

    def explained_details
      details = [@subjects.map(&:inspect).join(', ')]
      details << @attributes.map(&:inspect).join(', ') unless @attributes.empty?
      conditions = explained_conditions
      details << conditions if conditions
      details
    end

    def explained_conditions
      if with_scope?
        @conditions.where_values_hash.to_s
      elsif !conditions_empty?
        @conditions.inspect
      end
    end
  end
end
