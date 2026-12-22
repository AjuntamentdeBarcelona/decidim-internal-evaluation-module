# frozen_string_literal: true

require "spec_helper"

module Decidim::InternalEvaluation::Admin
  describe Permissions do
    subject { described_class.new(user, permission_action, context).permissions.allowed? }

    let(:organization) { create(:organization) }
    let(:context) do
      {
        current_organization: organization
      }
    end
    let(:action) do
      { scope: :admin, action: :read, subject: :internal_evaluation }
    end
    let(:permission_action) { Decidim::PermissionAction.new(**action) }

    context "when user is admin" do
      let(:user) { create(:user, :admin, organization:) }

      it { is_expected.to be_truthy }

      context "when scope is not admin" do
        let(:action) do
          { scope: :foo, action: :read, subject: :internal_evaluation }
        end

        it_behaves_like "permission is not set"
      end
    end

    context "when user is not admin" do
      let(:user) { create(:user, organization:) }

      it_behaves_like "permission is not set"
    end

    context "when managing an internal evaluation" do
      let(:component) { create(:proposal_component, organization:) }
      let(:proposal) { create(:proposal, component:) }
      let(:user) { create(:user, organization:) }
      let(:author) { user }
      let(:internal_evaluation) { create(:internal_evaluation, proposal:, author:) }
      let(:context) do
        {
          current_organization: organization,
          current_component: component,
          proposal:,
          internal_evaluation:
        }
      end
      let(:evaluator_role) { create(:participatory_process_user_role, role: :evaluator, user:, participatory_process: component.participatory_space) }

      shared_examples "an action restricted to the assigned author" do
        context "when the user is an evaluator assigned to the proposal" do
          before { create(:evaluation_assignment, proposal:, evaluator_role:) }

          it { is_expected.to be_truthy }

          context "when the user is also an admin" do
            let(:user) { create(:user, :admin, organization:) }

            it { is_expected.to be_truthy }
          end

          context "when the internal evaluation belongs to another evaluator" do
            let(:author) { create(:user, organization:) }

            it { is_expected.to be_falsey }
          end

          context "when there is no internal evaluation" do
            let(:internal_evaluation) { nil }

            it { is_expected.to be_falsey }
          end
        end

        context "when the user is an evaluator no longer assigned to the proposal" do
          before { evaluator_role }

          it { is_expected.to be_falsey }
        end

        context "when the user is an admin who is not the author" do
          let(:user) { create(:user, :admin, organization:) }
          let(:author) { create(:user, organization:) }

          it { is_expected.to be_falsey }
        end
      end

      context "when creating" do
        let(:action) do
          { scope: :admin, action: :create, subject: :internal_evaluation }
        end

        context "when the user is an evaluator assigned to the proposal" do
          before { create(:evaluation_assignment, proposal:, evaluator_role:) }

          it { is_expected.to be_truthy }
        end

        context "when the user is an evaluator not assigned to the proposal" do
          before { evaluator_role }

          it_behaves_like "permission is not set"
        end
      end

      context "when updating" do
        let(:action) do
          { scope: :admin, action: :update, subject: :internal_evaluation }
        end

        it_behaves_like "an action restricted to the assigned author"
      end

      context "when destroying" do
        let(:action) do
          { scope: :admin, action: :destroy, subject: :internal_evaluation }
        end

        it_behaves_like "an action restricted to the assigned author"
      end
    end
  end
end
