class ScansController < ApplicationController
  MAX_PHOTO_SIZE = 20.megabytes

  # Every scan is a paid API call.
  rate_limit to: 20, within: 1.hour, only: :create, with: -> { show_error :too_many, status: :too_many_requests }

  def new
  end

  # Photos are only read from the temporary upload and never saved.
  def create
    photo = params[:photo]
    return show_error(:no_photo) unless photo.is_a?(ActionDispatch::Http::UploadedFile)
    return show_error(:too_large) if photo.size > MAX_PHOTO_SIZE

    @guide = SortingGuide.new(PhotoAnalysis.new(photo.path).packaging)
    render :new
  rescue PhotoAnalysis::Error => error
    logger.warn "Photo analysis failed: #{error.message}"
    show_error :unreadable
  rescue Anthropic::Errors::Error => error
    logger.error "Claude request failed: #{error.class}: #{error.message}"
    show_error :unavailable, status: :service_unavailable
  end

  private
    def show_error(name, status: :unprocessable_entity)
      @error = t("scans.errors.#{name}")
      render :new, status: status
    end
end
