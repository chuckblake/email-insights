# frozen_string_literal: true

class AppDemo::StreamsController < AppDemo::BaseController
  def index
    @messages = AppDemo::Message.order(:created_at)
  end

  def create
    @message = AppDemo::Message.new(message_params)
    @message.author = current_user&.name.presence || message_params[:author].presence || "Anonymous"

    if @message.save
      head :ok
    else
      render turbo_stream: turbo_stream.replace(
        "message_form_errors",
        partial: "app_demo/streams/form_errors",
        locals: { message: @message }
      )
    end
  end

  def destroy
    @message = AppDemo::Message.find(params[:id])
    @message.destroy
    head :ok
  end

  private

  def message_params
    params.require(:app_demo_message).permit(:content, :author)
  end
end
