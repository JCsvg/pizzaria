class StoreMailer < ActionMailer::Base
  self.log_arguments = false if respond_to?(:log_arguments=)
  def notice(address, title, message)
    mail(from: 'pedidos@forno.test', to: address, subject: title) do |format|
      format.text { render plain: message }
      format.html { render html: helpers.simple_format(message) }
    end
  end
end
