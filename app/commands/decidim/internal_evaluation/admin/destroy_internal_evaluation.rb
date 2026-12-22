# frozen_string_literal: true

module Decidim
  module InternalEvaluation
    module Admin
      # A command with all the business logic when an evaluator deletes their
      # internal evaluation, leaving the proposal pending evaluation again.
      class DestroyInternalEvaluation < Decidim::Commands::DestroyResource
        protected

        def extra_params
          { resource: { title: resource.proposal.title } }
        end
      end
    end
  end
end
