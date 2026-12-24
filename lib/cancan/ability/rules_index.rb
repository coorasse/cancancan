# frozen_string_literal: true

module CanCan
  module Ability
    module RulesIndex
      private

      def positions_for_subject(subject)
        direct = subject == :all || subject.is_a?(Module) ? nil : @rules_index[subject]
        merge_rule_positions(direct, @rules_index[:all], ancestor_positions(subject))
      end

      def merge_rule_positions(direct, all, ancestors)
        return merge_two_positions(all, ancestors) if direct.nil?
        return direct if all.nil? && ancestors.empty?

        positions = direct.dup
        positions.concat(all) if all
        positions.concat(ancestors) unless ancestors.empty?
        positions.sort!
      end

      def merge_two_positions(first, second)
        return second if first.nil?
        return first if second.empty?

        (first + second).sort!
      end

      def ancestor_positions(subject)
        klass = subject.is_a?(Module) ? subject : subject.class
        @ancestor_positions_cache ||= {}
        @ancestor_positions_cache[klass] ||= collect_ancestor_positions(klass)
      end

      def collect_ancestor_positions(klass)
        list = []
        ancestors_for(klass).each do |ancestor|
          pos = @rules_index[ancestor]
          list.concat(pos) if pos
        end
        list.sort!.uniq! if list.size > 1
        list
      end

      def ancestors_for(klass)
        if active_record_class?(klass) && klass.respond_to?(:subclasses)
          klass.ancestors + klass.descendants
        else
          klass.ancestors
        end
      end

      def active_record_class?(subject)
        defined?(ActiveRecord::Base) && subject.is_a?(Class) && subject < ActiveRecord::Base
      end

      def any_subject_can?(action, subjects, attribute, *extra_args)
        subjects.each do |a_subject|
          result = subject_can?(action, a_subject, attribute, *extra_args)
          next if result.nil?

          return result
        end
        false
      end

      def evaluate_sti_subject(action, subject, attribute, *extra_args)
        found = false
        sti_classes(subject).each do |klass|
          behavior = matching_rule(action, klass, attribute, *extra_args)&.base_behavior
          next if behavior.nil?
          return true if behavior

          found = true
        end
        found ? false : nil
      end
    end
  end
end
