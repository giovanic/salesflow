module Api
  module V1
    class TagsController < ApplicationController
      before_action :require_organization!

      def index
        authorize Tag
        usage = Tagging.where(organization_id: Current.organization.id).group(:tag_id).count
        render_data(TagSerializer.many(policy_scope(Tag).ordered, usage: usage))
      end

      def create
        authorize Tag
        tag = Tag.create!(tag_params)
        render_data(TagSerializer.one(tag), status: :created)
      end

      def update
        tag = find_tag
        authorize tag
        tag.update!(tag_params)
        render_data(TagSerializer.one(tag))
      end

      def destroy
        tag = find_tag
        authorize tag
        tag.destroy!
        head :no_content
      end

      private

      def find_tag = policy_scope(Tag).find(params[:id])

      def tag_params = params.permit(:name, :color)
    end
  end
end
