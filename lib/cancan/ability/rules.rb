# frozen_string_literal: true

require_relative 'rules_index'

module CanCan
  module Ability
    module Rules
      include RulesIndex

      protected

      # Must be protected as an ability can merge with other abilities.
      # This means that an ability must expose their rules with another ability.
      def rules
        @rules ||= []
      end

      private

      def add_rule(rule)
        rules << rule
        add_rule_to_index(rule, rules.size - 1)
      end

      def add_rule_to_index(rule, position)
        @rules_index ||= {}
        @ancestor_positions_cache = nil

        subjects = rule.subjects.compact
        subjects << :all if subjects.empty?

        subjects.each do |subject|
          @rules_index[subject] ||= []
          @rules_index[subject] << position
        end
      end

      # Returns an array of Rule instances which match the action and subject
      # This does not take into consideration any hash conditions or block statements
      def relevant_rules(action, subject)
        return [] unless @rules

        # Actions are symbols in the rules, so 'destroy' must also match a `cannot :destroy`.
        action = action.to_sym if action.is_a?(String)

        relevant = possible_relevant_rules(subject).select do |rule|
          rule.expanded_actions = expand_actions(rule.actions)
          rule.relevant? action, subject
        end
        relevant.reverse!.uniq!
        optimize_order! relevant
        relevant
      end

      def possible_relevant_rules(subject)
        return rules if subject.is_a?(Hash)

        positions = positions_for_subject(subject)
        return [] if positions.empty?

        positions.map { |i| @rules[i] }
      end

      # Returns nil when no rule matches. A class that uses single table inheritance is checked together with
      # its subclasses, each one with the rules of its own ancestors: the check passes when any of them passes,
      # which is also when `accessible_by` can return records.
      def subject_can?(action, subject, attribute, *extra_args)
        if active_record_class?(subject)
          evaluate_sti_subject(action, subject, attribute, *extra_args)
        else
          matching_rule(action, subject, attribute, *extra_args)&.base_behavior
        end
      end

      def matching_rule(action, subject, attribute, *extra_args)
        relevant_rules_for_match(action, subject).detect do |rule|
          rule.matches_conditions?(action, subject, attribute, *extra_args) && rule.matches_attributes?(attribute)
        end
      end

      def sti_classes(subject)
        return [subject] unless defined?(ActiveRecord::Base) && subject.is_a?(Class) && subject < ActiveRecord::Base

        [subject, *subject.descendants.select { |klass| StiDetector.sti_class?(klass) }]
      end

      def relevant_rules_for_match(action, subject)
        rules = relevant_rules(action, subject)
        rules.reject! { |rule| rule.only_for_subclasses_of?(subject) } if subject.is_a?(Class)
        rules.each do |rule|
          next unless rule.only_raw_sql?

          raise Error,
                "The can? and cannot? call cannot be used with a raw sql 'can' definition. " \
                "The checking code cannot be determined for #{action.inspect} #{subject.inspect}"
        end
      end

      def relevant_rules_for_query(action, subject)
        rules = relevant_rules(action, subject).reject do |rule|
          # reject 'cannot' rules with attributes when doing queries
          rule.base_behavior == false && rule.attributes.present?
        end
        if rules.any?(&:only_block?)
          raise Error, "The accessible_by call cannot be used with a block 'can' definition." \
            "The SQL cannot be determined for #{action.inspect} #{subject.inspect}"
        end
        rules
      end

      # Optimizes the order of the rules, so that rules with the :all subject are evaluated first.
      def optimize_order!(rules)
        first_can_in_group = -1
        rules.each_with_index do |rule, i|
          (first_can_in_group = -1) && next unless rule.base_behavior
          (first_can_in_group = i) && next if first_can_in_group == -1
          next unless rule.subjects == [:all]

          rules[i] = rules[first_can_in_group]
          rules[first_can_in_group] = rule
          first_can_in_group += 1
        end
      end
    end
  end
end
