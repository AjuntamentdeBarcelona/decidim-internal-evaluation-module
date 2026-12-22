# frozen_string_literal: true

require "spec_helper"

describe "Internal evaluations management" do
  let(:organization) { create(:organization) }
  let(:participatory_process) { create(:participatory_process, organization:) }
  let(:component) { create(:proposal_component, participatory_space: participatory_process) }
  let(:proposal) { create(:proposal, component:) }

  let(:evaluator) { create(:user, :confirmed, :admin_terms_accepted, organization:) }
  let(:evaluator_role) { create(:participatory_process_user_role, role: :evaluator, user: evaluator, participatory_process:) }
  let(:another_evaluator) { create(:user, :confirmed, :admin_terms_accepted, organization:) }
  let(:another_evaluator_role) { create(:participatory_process_user_role, role: :evaluator, user: another_evaluator, participatory_process:) }
  let(:admin) { create(:user, :confirmed, :admin, organization:) }

  let!(:internal_evaluation) { create(:internal_evaluation, proposal:, author: evaluator, body: "Original body") }
  let(:new_state) { create(:proposal_state, component:, token: "new_state") }

  let(:router) { Decidim::EngineRouter.admin_proxy(component) }
  let(:internal_evaluation_path) { router.proposal_internal_evaluation_path(proposal, internal_evaluation) }
  let(:unauthorized_message) { "You are not authorized to perform this action." }

  before do
    create(:evaluation_assignment, proposal:, evaluator_role:)
    create(:evaluation_assignment, proposal:, evaluator_role: another_evaluator_role)

    host! organization.host
    login_as current_user, scope: :user
  end

  describe "PATCH update" do
    let(:params) { { internal_evaluation: { internal_state: new_state.token, body: "Changed body" } } }

    context "when the user is the author" do
      let(:current_user) { evaluator }

      it "updates the internal evaluation" do
        patch(internal_evaluation_path, params:)

        expect(flash[:notice]).to eq("Internal evaluation successfully updated.")
        expect(internal_evaluation.reload.body).to eq("Changed body")
        expect(internal_evaluation.internal_state).to eq(new_state)
      end
    end

    context "when the user is another evaluator assigned to the same proposal" do
      let(:current_user) { another_evaluator }

      it "does not update the internal evaluation" do
        patch(internal_evaluation_path, params:)

        expect(flash[:alert]).to eq(unauthorized_message)
        expect(internal_evaluation.reload.body).to eq("Original body")
        expect(internal_evaluation.internal_state).not_to eq(new_state)
      end
    end

    context "when the user is an admin" do
      let(:current_user) { admin }

      it "does not update the internal evaluation" do
        patch(internal_evaluation_path, params:)

        expect(flash[:alert]).to eq(unauthorized_message)
        expect(internal_evaluation.reload.body).to eq("Original body")
      end
    end
  end

  describe "DELETE destroy" do
    context "when the user is the author" do
      let(:current_user) { evaluator }

      it "destroys the internal evaluation" do
        expect { delete(internal_evaluation_path) }.to change(Decidim::InternalEvaluation::InternalEvaluation, :count).by(-1)

        expect(flash[:notice]).to eq("Internal evaluation successfully deleted.")
        expect(response).to redirect_to(router.proposal_path(id: proposal.id))
      end

      it "keeps the evaluation assignment" do
        expect { delete(internal_evaluation_path) }.not_to change(Decidim::Proposals::EvaluationAssignment, :count)
      end

      context "when the evaluator has been unassigned from the proposal" do
        before do
          Decidim::Proposals::EvaluationAssignment.where(proposal:, evaluator_role:).destroy_all
        end

        it "does not destroy the internal evaluation" do
          expect { delete(internal_evaluation_path) }.not_to change(Decidim::InternalEvaluation::InternalEvaluation, :count)

          expect(flash[:alert]).to eq(unauthorized_message)
        end
      end

      context "when the internal evaluation cannot be destroyed" do
        before do
          # rubocop:disable RSpec/AnyInstance
          allow_any_instance_of(Decidim::InternalEvaluation::InternalEvaluation).to receive(:destroy!).and_raise(ActiveRecord::RecordNotDestroyed)
          # rubocop:enable RSpec/AnyInstance
        end

        it "shows an error" do
          expect { delete(internal_evaluation_path) }.not_to change(Decidim::InternalEvaluation::InternalEvaluation, :count)

          expect(flash[:alert]).to eq("There was a problem deleting the internal evaluation.")
        end
      end
    end

    context "when the user is another evaluator assigned to the same proposal" do
      let(:current_user) { another_evaluator }

      it "does not destroy the internal evaluation" do
        expect { delete(internal_evaluation_path) }.not_to change(Decidim::InternalEvaluation::InternalEvaluation, :count)

        expect(flash[:alert]).to eq(unauthorized_message)
      end
    end

    context "when the user is an admin" do
      let(:current_user) { admin }

      it "does not destroy the internal evaluation" do
        expect { delete(internal_evaluation_path) }.not_to change(Decidim::InternalEvaluation::InternalEvaluation, :count)

        expect(flash[:alert]).to eq(unauthorized_message)
      end
    end
  end
end
