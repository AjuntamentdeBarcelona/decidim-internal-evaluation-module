# frozen_string_literal: true

module Decidim
  module InternalEvaluation
    module AdminLog
      # This class holds the logic to present a `Decidim::InternalEvaluation::InternalEvaluation`
      # for the `AdminLog` log.
      #
      # The resource name shown in the log is the title of the evaluated proposal,
      # which the commands store in the extra data of the action log.
      class InternalEvaluationPresenter < Decidim::Log::BasePresenter
        private

        def action_string
          case action
          when "create", "update", "delete"
            "decidim.internal_evaluation.admin_log.internal_evaluation.#{action}"
          else
            super
          end
        end
      end
    end
  end
end
