class ApplicationController < ActionController::Base
  protect_from_forgery with: :exception

  private

  # Lives here rather than in Admin::BaseController because the login page
  # renders the admin layout while nobody is signed in yet.
  def current_admin
    @current_admin ||= AdminUser.find_by(id: session[:admin_id])
  end
  helper_method :current_admin
end
