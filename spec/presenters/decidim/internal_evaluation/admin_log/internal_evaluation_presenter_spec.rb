# frozen_string_literal: true

require "spec_helper"

module Decidim
  module InternalEvaluation
    module AdminLog
      describe InternalEvaluationPresenter, type: :helper do
        subject { described_class.new(action_log, helper).present }

        let(:proposal) { create(:proposal, title: { en: "My proposal" }) }
        let(:user) { create(:user, organization: proposal.organization) }
        let(:internal_evaluation) { create(:internal_evaluation, proposal:, author: user) }
        let(:action_log) do
          Decidim::ActionLogger.log(action, user, internal_evaluation, nil, resource: { title: proposal.title })
        end

        before do
          helper.extend(Decidim::ApplicationHelper)
          helper.extend(Decidim::TranslationsHelper)
        end

        it "is the presenter used for the admin log" do
          expect(Decidim::InternalEvaluation::InternalEvaluation.log_presenter_class_for(:admin_log)).to eq(described_class)
        end

        context "when the action is create" do
          let(:action) { "create" }

          it "explains that the internal evaluation was created" do
            expect(subject).to include("created their internal evaluation of the")
            expect(subject).to include("My proposal")
            expect(subject).to include(user.name)
          end
        end

        context "when the action is update" do
          let(:action) { "update" }

          it "explains that the internal evaluation was updated" do
            expect(subject).to include("updated their internal evaluation of the")
            expect(subject).to include("My proposal")
          end
        end

        context "when the action is delete" do
          let(:action) { "delete" }
          let(:action_log) do
            Decidim::InternalEvaluation::Admin::DestroyInternalEvaluation.call(internal_evaluation, user)
            Decidim::ActionLog.last
          end

          it "explains that the internal evaluation was deleted" do
            expect(action_log.resource).to be_nil
            expect(subject).to include("deleted their internal evaluation of the")
            expect(subject).to include("My proposal")
            expect(subject).to include(user.name)
          end
        end
      end
    end
  end
end
