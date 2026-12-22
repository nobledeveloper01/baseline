module Api
  module V1
    class ControlAdoptionsController < ApplicationController
      PAGE = 50

      def index
        authorize ControlAdoption

        # Filtered in two stages. The category chips show how many controls
        # sit in each category, so they are counted *before* a category is
        # chosen: counting after it would show the chosen category's own size
        # and nothing beside it to compare against.
        within_framework = filter_by_status(filter_by_framework(base_scope))
        shown = filter_by_category(within_framework)

        total = shown.count
        pages = [ (total / PAGE.to_f).ceil, 1 ].max
        page = params[:page].to_i.clamp(1, pages)

        render json: {
          adoptions: page_of(shown, page).map { |a| ControlAdoptionSerializer.new(a).as_json },
          # Coverage describes what the reader is actually looking at, so it
          # follows every filter — including the category — and never the
          # page, which would make the numbers change as they turned pages.
          summary: Coverage.new(shown).as_json,
          categories: category_counts(within_framework),
          page: page, pages: pages, total: total, per_page: PAGE
        }
      end

      def update
        adoption = policy_scope(ControlAdoption).find(params[:id])
        authorize adoption
        before = adoption.status
        adoption.update!(adoption_params)
        if before != adoption.status
          AuditEvent.record!(
            action: "control_adoption.status_changed", subject: adoption,
            changeset: { from: before, to: adoption.status,
                         control: adoption.control.reference }
          )
        end
        render json: { adoption: ControlAdoptionSerializer.new(adoption).as_json }
      end

      private

      def base_scope
        policy_scope(ControlAdoption).joins(control: :framework)
      end

      def filter_by_framework(scope)
        return scope if params[:framework].blank?

        scope.where(frameworks: { code: params[:framework] })
      end

      def filter_by_status(scope)
        return scope if params[:status].blank?

        scope.where(status: params[:status])
      end

      def filter_by_category(scope)
        return scope if params[:category].blank?

        scope.where(controls: { category: params[:category] })
      end

      # Ordered explicitly. Without this the database is free to return rows
      # in any order it likes, which is harmless while every row is on one
      # page and silently drops or repeats controls once they are not.
      #
      # By catalogue order rather than by reference string: sorted as text,
      # A.10 comes before A.9, and 1.10 before 1.2.
      def page_of(scope, page)
        scope.includes(:owner, :evidences, control: :framework)
             .order("frameworks.code ASC, controls.id ASC")
             .offset((page - 1) * PAGE).limit(PAGE)
      end

      def category_counts(scope)
        scope.group("controls.category").count
             .filter_map { |name, count| { name: name, count: count } if name.present? }
             .sort_by { |c| c[:name] }
      end

      def adoption_params
        params.expect(control_adoption: %i[status implementation_note owner_id
                                           last_reviewed_on review_interval_days])
      end
    end
  end
end
