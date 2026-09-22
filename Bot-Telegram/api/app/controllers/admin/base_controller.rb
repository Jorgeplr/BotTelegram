module Admin
  class BaseController < ApplicationController
    layout "admin"

    before_action :require_admin

    private

    def require_admin
      redirect_to new_admin_session_path, alert: "Inicia sesión para continuar." if current_admin.nil?
    end
  end
end
