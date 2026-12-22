# frozen_string_literal: true

require "spec_helper"

describe "Admin manages internal evaluations" do
  let(:manifest_name) { "proposals" }
  let!(:assigned_proposal) { create(:proposal, component: current_component) }
  let(:participatory_process) { create(:participatory_process, :with_steps, organization:) }
  let!(:evaluator_user) { create(:user, organization:) }
  let!(:evaluator_role) { create(:participatory_process_user_role, role: :evaluator, user: evaluator_user, participatory_process:) }
  let!(:evaluation_assignment) { create(:evaluation_assignment, proposal: assigned_proposal, evaluator_role:) }
  let!(:evaluation) { create(:internal_evaluation, proposal: assigned_proposal, author: evaluator_user, body: "Great proposal!") }

  include_context "when managing a component as an admin"

  def visit_proposal
    visit current_path

    within "tr", text: translated(assigned_proposal.title) do
      page.find(".table-list__actions").click
      click_on "Answer proposal"
    end
  end

  context "when the admin is not an evaluator" do
    before { visit_proposal }

    it "cannot edit or delete the internal evaluations of the evaluators" do
      within "tr", text: evaluator_user.name do
        expect(page).to have_content("Great proposal!")
        expect(page).to have_no_css("[data-action='evaluate']")
        expect(page).to have_no_css("[data-action='delete-evaluation']")
        expect(page).to have_css("[data-action='unassign-evaluator']")
      end
    end

    it "can still unassign the evaluator, which removes the internal evaluation" do
      within "tr", text: evaluator_user.name do
        accept_confirm { page.find("[data-action='unassign-evaluator']").click }
      end

      expect(page).to have_admin_callout("Evaluator unassigned from proposals successfully.")

      expect(Decidim::Proposals::EvaluationAssignment.where(proposal: assigned_proposal)).to be_empty
      expect(Decidim::InternalEvaluation::InternalEvaluation.where(id: evaluation.id)).to be_empty
    end
  end

  context "when the admin is also an evaluator assigned to the proposal" do
    let!(:admin_evaluator_role) { create(:participatory_process_user_role, role: :evaluator, user:, participatory_process:) }
    let!(:admin_evaluation_assignment) { create(:evaluation_assignment, proposal: assigned_proposal, evaluator_role: admin_evaluator_role) }
    let!(:admin_evaluation) { create(:internal_evaluation, proposal: assigned_proposal, author: user, body: "Evaluated by the admin") }

    before { visit_proposal }

    it "can delete only their own internal evaluation without being unassigned" do
      within "tr", text: evaluator_user.name do
        expect(page).to have_no_css("[data-action='delete-evaluation']")
      end

      within "tr", text: user.name do
        expect(page).to have_css("[data-action='unassign-evaluator']")

        accept_confirm { page.find("[data-action='delete-evaluation']").click }
      end

      expect(page).to have_content("Internal evaluation successfully deleted.")

      within "#accordion-internal-evaluations" do
        expect(page).to have_content("1 out of 2 evaluations")
      end

      within "tr", text: user.name do
        expect(page).to have_no_content("Evaluated by the admin")
      end

      expect(Decidim::InternalEvaluation::InternalEvaluation.where(id: admin_evaluation.id)).to be_empty
      expect(Decidim::InternalEvaluation::InternalEvaluation.where(id: evaluation.id)).to exist
      expect(Decidim::Proposals::EvaluationAssignment.where(proposal: assigned_proposal).count).to eq(2)
    end

    it "shows the deletion in the admin log" do
      within "tr", text: user.name do
        accept_confirm { page.find("[data-action='delete-evaluation']").click }
      end

      expect(page).to have_content("Internal evaluation successfully deleted.")

      visit decidim_admin.logs_path

      expect(page).to have_content("deleted their internal evaluation of the #{translated(assigned_proposal.title)} proposal")
    end
  end
end
