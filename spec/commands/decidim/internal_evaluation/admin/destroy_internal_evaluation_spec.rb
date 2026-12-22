# frozen_string_literal: true

require "spec_helper"

module Decidim
  module InternalEvaluation
    module Admin
      describe DestroyInternalEvaluation do
        subject { described_class.new(internal_evaluation, user) }

        let(:proposal) { create(:proposal) }
        let(:user) { create(:user, organization: proposal.organization) }
        let!(:internal_evaluation) { create(:internal_evaluation, proposal:, author: user) }
        let!(:another_internal_evaluation) { create(:internal_evaluation, proposal:) }

        it "broadcasts ok" do
          expect { subject.call }.to broadcast(:ok)
        end

        it "destroys only the given internal evaluation" do
          expect { subject.call }.to change(Decidim::InternalEvaluation::InternalEvaluation, :count).by(-1)

          expect(Decidim::InternalEvaluation::InternalEvaluation.where(id: internal_evaluation.id)).to be_empty
          expect(proposal.internal_evaluations.reload).to contain_exactly(another_internal_evaluation)
        end

        it "leaves the proposal as not evaluated by the user" do
          subject.call

          expect(Decidim::Proposals::Proposal.not_evaluated_by(user)).to include(proposal)
          expect(Decidim::Proposals::Proposal.evaluated_by(user)).not_to include(proposal)
        end

        it "traces the action" do
          expect(Decidim.traceability)
            .to receive(:perform_action!)
            .with(:delete, internal_evaluation, user, resource: { title: proposal.title })
            .and_call_original

          expect { subject.call }.to change(Decidim::ActionLog, :count).by(1)

          action_log = Decidim::ActionLog.last
          expect(action_log.action).to eq("delete")
          expect(action_log.user).to eq(user)
          expect(action_log.resource_type).to eq("Decidim::InternalEvaluation::InternalEvaluation")
          expect(action_log.extra["resource"]["title"]).to eq(proposal.title)
        end

        context "when the internal evaluation cannot be destroyed" do
          before do
            allow(internal_evaluation).to receive(:destroy!).and_raise(ActiveRecord::RecordNotDestroyed)
          end

          it "broadcasts invalid" do
            expect { subject.call }.to broadcast(:invalid)
          end
        end
      end
    end
  end
end
