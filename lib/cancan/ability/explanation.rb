# frozen_string_literal: true

module CanCan
  module Ability
    module Explanation
      # Tells which rule decides `can?` for the given arguments, and where it is defined.
      # It returns nil when no rule matches, which means access is denied by default.
      #
      #   ability.explain(:read, post)
      #   # => "cannot :read, Post, {:state=>\"draft\"} (app/models/ability.rb:14)"
      #
      def explain(action, subject, attribute = nil, *extra_args)
        action = action.to_sym if action.is_a?(String)
        extract_subjects(subject).each do |a_subject|
          rules = sti_classes(a_subject).map { |klass| matching_rule(action, klass, attribute, *extra_args) }.compact
          return (rules.find(&:base_behavior) || rules.first).explanation unless rules.empty?
        end
        nil
      end

      private

      # Remembers where the rule is defined: the line that called `can` or `cannot`.
      def build_rule(base_behavior, action, subject, attributes_and_conditions, block)
        rule = Rule.new(base_behavior, action, subject, *attributes_and_conditions, &block)
        location = caller_locations(2, 1)&.first
        rule.defined_at = "#{location.path}:#{location.lineno}" if location
        rule
      end
    end
  end
end
