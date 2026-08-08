# frozen_string_literal: true

class AppDemo::TablesController < AppDemo::BaseController
  def index
    sort_state = AppDemo::Message.sort_state(params)

    @messages = AppDemo::Message.sorted_by(params).page(params[:page]).per(3)

    @sort_column = sort_state[:column]
    @sort_direction = sort_state[:direction]
  end

  def bulk_action
    messages = AppDemo::Message.where(id: params[:ids])
    dom_ids = messages.map { |m| ActionView::RecordIdentifier.dom_id(m) }

    messages.destroy_all

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: dom_ids.map { |id| turbo_stream.remove(id) }
      end
      format.html { redirect_to app_demo_tables_path, notice: "Messages deleted." }
    end
  end
end
