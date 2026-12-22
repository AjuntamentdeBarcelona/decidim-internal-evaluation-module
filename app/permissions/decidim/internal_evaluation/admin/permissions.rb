# frozen_string_literal: true

module Decidim
  module InternalEvaluation
    module Admin
      class Permissions < Decidim::DefaultPermissions
        def permissions
          return permission_action if permission_action.scope != :admin

          if permission_action.subject == :internal_evaluation
            case permission_action.action
            when :create
              allow! if can_evaluate_proposal?
            when :update, :destroy
              # Only the author, while still assigned to the proposal, can change or
              # delete an internal evaluation. Not even admins can do it for others.
              toggle_allow(can_evaluate_proposal? && own_internal_evaluation?)
            end
          end

          return permission_action unless user&.admin?

          allow! if can_access?

          permission_action
        end

        private

        def can_evaluate_proposal?
          user_evaluator_role.present? && evaluator_assigned_to_proposal?
        end

        def proposal
          @proposal ||= context.fetch(:proposal, nil)
        end

        def internal_evaluation
          @internal_evaluation ||= context.fetch(:internal_evaluation, nil)
        end

        def own_internal_evaluation?
          internal_evaluation.present? && user.present? && internal_evaluation.decidim_author_id == user.id
        end

        def can_access?
          permission_action.subject == :internal_evaluation &&
            permission_action.action == :read
        end

        def user_evaluator_role
          @user_evaluator_role ||= space.user_roles(:evaluator).find_by(user:)
        end

        def evaluator_assigned_to_proposal?
          @evaluator_assigned_to_proposal ||=
            Decidim::Proposals::EvaluationAssignment
            .where(proposal:, evaluator_role: user_evaluator_role)
            .any?
        end
      end
    end
  end
end
