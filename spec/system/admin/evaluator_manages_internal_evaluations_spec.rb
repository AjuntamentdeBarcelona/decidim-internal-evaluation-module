# frozen_string_literal: true

require "spec_helper"

describe "Evaluator manages internal evaluations" do
  let(:manifest_name) { "proposals" }
  let!(:assigned_proposal) { create(:proposal, component: current_component) }
  let!(:unassigned_proposal) { create(:proposal, component: current_component) }
  let(:participatory_process) { create(:participatory_process, :with_steps, organization:) }
  let(:participatory_space_path) do
    decidim_admin_participatory_processes.edit_participatory_process_path(participatory_process)
  end
  let!(:user) { create(:user, organization:) }
  let!(:evaluator_role) { create(:participatory_process_user_role, role: :evaluator, user:, participatory_process:) }
  let!(:another_user) { create(:user, organization:) }
  let!(:another_evaluator_role) { create(:participatory_process_user_role, role: :evaluator, user: another_user, participatory_process:) }

  include Decidim::ComponentPathHelper

  include_context "when managing a component as an admin"

  before do
    user.update(admin: false)

    create(:evaluation_assignment, proposal: assigned_proposal, evaluator_role:)
    create(:evaluation_assignment, proposal: assigned_proposal, evaluator_role: another_evaluator_role)
  end

  context "when in the proposal page" do
    before do
      visit current_path

      within "tr", text: translated(assigned_proposal.title) do
        page.find(".table-list__actions").click
        click_on "Answer proposal"
      end
    end

    it "shows all evaluators" do
      within "#accordion-internal-evaluations" do
        expect(page).to have_content("0 out of 2 evaluations")
        expect(page).to have_content(user.name)
        expect(page).to have_content(another_user.name)
      end
    end

    it "does not show the delete button when there is no evaluation" do
      within "#accordion-internal-evaluations" do
        expect(page).to have_css("[data-action='evaluate']")
        expect(page).to have_no_css("[data-action='delete-evaluation']")
      end
    end

    context "when creating an evaluation" do
      it "cannot create an invalid evaluation" do
        page.find("[data-action='evaluate']").click

        expect do
          within "div.evaluate-modal" do
            click_on "Save"
          end
        end.not_to change(Decidim::InternalEvaluation::InternalEvaluation, :count)

        expect(page).to have_content("Body cannot be blank")
      end

      it "can only create an internal evaluation for themselves" do
        within "tr", text: another_user.name do
          expect(page).to have_no_css("[data-action='evaluate']")
        end

        within "tr", text: user.name do
          expect(page).to have_css("[data-action='evaluate']")

          page.find("[data-action='evaluate']").click
        end

        expect do
          within "div.evaluate-modal" do
            choose "Accepted"
            fill_in_editor :internal_evaluation_body, with: "Great proposal"

            click_on "Save"
          end

          expect(page).to have_content("Internal evaluation successfully created.")
        end.to change(Decidim::InternalEvaluation::InternalEvaluation, :count).by(1)

        expect(page).to have_content("1 out of 2 evaluations")
      end
    end
  end

  context "when evaluation already exists" do
    let!(:evaluation) { create(:internal_evaluation, proposal: assigned_proposal, author: user, body: "Great proposal!") }

    before do
      visit current_path

      within "tr", text: translated(assigned_proposal.title) do
        page.find(".table-list__actions").click
        click_on "Answer proposal"
      end
    end

    it "shows the evaluation status and content" do
      within "tr", text: user.name do
        expect(page).to have_content(translated(evaluation.internal_state.title))
        expect(page).to have_content(evaluation.body)
      end
    end

    it "can edit owned internal evaluations" do
      within "tr", text: another_user.name do
        expect(page).to have_no_css("[data-action='evaluate']")
      end

      within "tr", text: user.name do
        expect(page).to have_css("[data-action='evaluate']")

        page.find("[data-action='evaluate']").click
      end

      expect do
        within "div.evaluate-modal" do
          expect(page).to have_checked_field(translated(evaluation.internal_state.title))
          choose "Accepted"
          fill_in_editor :internal_evaluation_body, with: "Change"

          click_on "Save"
        end
      end.not_to change(Decidim::InternalEvaluation::InternalEvaluation, :count)

      expect(page).to have_content("Internal evaluation successfully updated.")
      evaluation.reload

      expect(evaluation.internal_state.token).to eq("accepted")
      expect(evaluation.body).to eq("<p>Change</p>")
    end

    context "when another evaluator has also evaluated the proposal" do
      let!(:another_evaluation) { create(:internal_evaluation, proposal: assigned_proposal, author: another_user, body: "Not so great") }

      before do
        page.refresh
      end

      it "can only delete owned internal evaluations" do
        within "#accordion-internal-evaluations" do
          expect(page).to have_content("2 out of 2 evaluations")
        end

        within "tr", text: another_user.name do
          expect(page).to have_no_css("[data-action='delete-evaluation']")
        end

        within "tr", text: user.name do
          accept_confirm { page.find("[data-action='delete-evaluation']").click }
        end

        expect(page).to have_content("Internal evaluation successfully deleted.")

        within "#accordion-internal-evaluations" do
          expect(page).to have_content("1 out of 2 evaluations")
        end

        within "tr", text: user.name do
          expect(page).to have_no_content("Great proposal!")
          expect(page).to have_css("[data-action='evaluate']")
          expect(page).to have_no_css("[data-action='delete-evaluation']")
        end

        within "tr", text: another_user.name do
          expect(page).to have_content("Not so great")
        end

        expect(Decidim::InternalEvaluation::InternalEvaluation.where(id: evaluation.id)).to be_empty
        expect(Decidim::InternalEvaluation::InternalEvaluation.where(id: another_evaluation.id)).to exist
        expect(Decidim::Proposals::EvaluationAssignment.where(proposal: assigned_proposal).count).to eq(2)
      end

      it "does not delete the evaluation when the confirmation is dismissed" do
        within "tr", text: user.name do
          dismiss_confirm { page.find("[data-action='delete-evaluation']").click }
        end

        within "tr", text: user.name do
          expect(page).to have_content("Great proposal!")
        end

        expect(Decidim::InternalEvaluation::InternalEvaluation.where(id: evaluation.id)).to exist
      end

      it "shows the proposal as not evaluated after deleting the evaluation" do
        within "tr", text: user.name do
          accept_confirm { page.find("[data-action='delete-evaluation']").click }
        end

        expect(page).to have_content("Internal evaluation successfully deleted.")

        visit "#{manage_component_path(current_component)}?q[evaluated_by_user]=false"
        expect(page).to have_css("tr", text: translated(assigned_proposal.title))

        visit "#{manage_component_path(current_component)}?q[evaluated_by_user]=true"
        expect(page).to have_css(".filters__section")
        expect(page).to have_no_css("tr", text: translated(assigned_proposal.title))
      end
    end
  end
end
