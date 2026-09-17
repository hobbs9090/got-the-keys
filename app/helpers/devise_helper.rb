module DeviseHelper
  # Label text for a Devise form field, using the same lookup `f.label` would (helpers.label.<model>.<attr>).
  def devise_label_text(resource, attribute)
    I18n.t("helpers.label.#{resource.model_name.i18n_key}.#{attribute}", default: resource.class.human_attribute_name(attribute))
  end

  # Devise forms share the same focusable, field-linked error summary as every other form.
  def devise_error_messages!
    return "" if resource.errors.empty?

    render "shared/errors", object: resource
  end
end
