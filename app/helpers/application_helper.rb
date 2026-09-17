module ApplicationHelper
  AUTH_META_CONTROLLERS = %w[
    admin/sessions
    devise/confirmations
    devise/passwords
    devise/registrations
    devise/sessions
    devise/unlocks
    users/passwords
  ].freeze
  CATALOGUE_META_CONTROLLERS = %w[
    for_rent
    for_sale
    properties
    searches
  ].freeze
  CATALOGUE_CANONICAL_QUERY_KEYS = %w[
    q
    sale_status
    min_price
    max_price
    min_bedrooms
    minimum_bedrooms
    town
    town_city
  ].freeze

  IMAGE_INTRINSIC_DIMENSIONS = {
    "gotthekeys-wordmark-green.svg" => [1600, 360],
    "gotthekeys-wordmark-green-dark.svg" => [1600, 360],
    "contact_hero_ai.svg" => [1200, 900],
    "contact_concierge_ai.svg" => [900, 760],
    "contact_avatar_ai_1.svg" => [768, 768],
    "contact_avatar_ai_2.svg" => [768, 768],
    "contact_avatar_ai_3.svg" => [768, 768],
    "placeholder_world.svg" => [900, 550],
    "properties/property_placeholder_listing.svg" => [1000, 675],
    "hero_1.webp" => [641, 392],
    "hero_2.webp" => [641, 392],
    "hero_3.webp" => [641, 392],
    "hero_4.webp" => [641, 392],
    "hero_5.webp" => [641, 392],
    "welcome_1.webp" => [480, 360]
  }.freeze


  def title(page_title, options={})
    content_for(:title, page_title.to_s)
    return content_tag(:h1, page_title, options)
  end

  def page_title
    explicit_title = content_for(:title).to_s.squish
    return explicit_title if explicit_title.present?

    defaults = [:"ui.seo.titles.#{controller_path.tr('/', '.')}.default"]
    defaults << :"ui.seo.titles.admin.default" if admin_namespace?
    defaults << t("gotthekeys.gotthekeys", default: "GotTheKeys")

    I18n.t(
      :"ui.seo.titles.#{controller_path.tr('/', '.')}.#{action_name}",
      default: defaults
    ).to_s.squish
  end

  def meta_description(description)
    content_for(:meta_description, description.to_s.squish)
    nil
  end

  def meta_robots(content)
    content_for(:meta_robots, content.to_s.squish)
    nil
  end

  def page_meta_description
    explicit_description = content_for(:meta_description).to_s.squish
    return explicit_description if explicit_description.present?

    I18n.t(
      :"ui.seo.descriptions.#{controller_path.tr('/', '.')}.#{action_name}",
      default: [
        :"ui.seo.descriptions.#{controller_path.tr('/', '.')}.default",
        generated_meta_description
      ]
    ).to_s.squish
  end

  def page_meta_robots
    content_for(:meta_robots).to_s.squish.presence || default_meta_robots_content
  end

  def page_canonical_url
    return if request.blank?

    query = canonical_query_parameters.to_query
    path = canonical_request_path
    query.present? ? "#{request.base_url}#{path}?#{query}" : "#{request.base_url}#{path}"
  end

  def appointment_status_badge_class(status)
    {
      "pending" => "badge badge--warning",
      "confirmed" => "badge badge--success",
      "rescheduled" => "badge badge--accent",
      "cancelled" => "badge badge--danger",
      "completed" => "badge badge--accent",
      "no_show" => "badge badge--danger"
    }.fetch(status.to_s, "badge")
  end

  def enquiry_status_badge_class(status)
    {
      "new" => "badge badge--warning",
      "contacted" => "badge badge--accent",
      "qualified" => "badge badge--success",
      "unqualified" => "badge badge--muted",
      "archived" => "badge badge--neutral"
    }.fetch(status.to_s, "badge")
  end

  def enquiry_source_label(source_type)
    I18n.t("ui.enquiries.source_types.#{source_type}", default: source_type.to_s.tr("_", " ").humanize)
  end

  def public_enquiry_source_options(property)
    source_types =
      if property.sale_status == Property::SALE_STATUSES[:for_rent]
        %w[general_enquiry letting_enquiry application_question]
      else
        %w[general_enquiry brochure_request offer_enquiry]
      end

    source_types.map { |source| [enquiry_source_label(source), source] }
  end

  def uk_phone_pattern
    "(?:\\+44|0)[0-9\\s().-]{9,18}"
  end

  def offer_status_badge_class(status)
    {
      "received" => "badge badge--warning",
      "accepted" => "badge badge--success",
      "rejected" => "badge badge--danger",
      "withdrawn" => "badge badge--muted",
      "completed" => "badge badge--neutral"
    }.fetch(status.to_s, "badge")
  end

  def rental_application_status_badge_class(status)
    {
      "received" => "badge badge--warning",
      "referencing" => "badge badge--accent",
      "approved" => "badge badge--success",
      "rejected" => "badge badge--danger",
      "withdrawn" => "badge badge--muted"
    }.fetch(status.to_s, "badge")
  end

  def formatted_date_time(value)
    return if value.blank?

    timestamp = value.in_time_zone
    "#{l(timestamp, format: :long)} #{timestamp.zone}"
  end

  def formatted_public_date_time(value)
    return if value.blank?

    l(value.in_time_zone, format: :long)
  end

  def formatted_calendar_date(value)
    return if value.blank?

    l(value.to_date, format: :calendar_heading)
  end

  def formatted_calendar_slot_summary(value)
    return if value.blank?

    "#{formatted_calendar_date(value)} \u00b7 #{l(value, format: :time_only)}"
  end

  def display_number(value)
    return if value.blank? && value != 0

    number_with_delimiter(value, delimiter: ",")
  end

  def translate_count(key, count, **options)
    t(key, **options.merge(count:, display_count: display_number(count)))
  end

  def appointment_slot_picker_payload(slots)
    slots
      .group_by { |slot| slot.starts_at.to_date }
      .map do |date, day_slots|
        {
          key: date.iso8601,
          label: formatted_calendar_date(date),
          weekday: l(date, format: :calendar_day),
          day_number: l(date, format: "%d"),
          month_label: l(date, format: "%b"),
          times: day_slots.map do |slot|
            {
              value: slot.starts_at.iso8601,
              label: l(slot.starts_at, format: :time_only),
              finish_label: l(slot.ends_at, format: :time_only),
              group_viewing: slot.group_viewing
            }
          end
        }
      end
  end

  def appointment_slot_picker_calendar_months(picker_slots)
    return [] if picker_slots.blank?

    available_days = picker_slots.index_by { |day| Date.iso8601(day.fetch(:key)) }
    first_date = available_days.keys.min
    last_date = available_days.keys.max
    month_cursor = first_date.beginning_of_month
    months = []

    while month_cursor <= last_date.beginning_of_month
      month_start = month_cursor.beginning_of_month
      month_end = month_cursor.end_of_month
      leading_padding = (month_start.wday + 6) % 7
      trailing_padding = 6 - ((month_end.wday + 6) % 7)
      grid_start = month_start - leading_padding
      grid_end = month_end + trailing_padding

      months << {
        key: month_cursor.strftime("%Y-%m"),
        label: l(month_cursor, format: "%B %Y"),
        cells: (grid_start..grid_end).map do |date|
          day = available_days[date]

          {
            key: date.iso8601,
            label: l(date, format: :long),
            day_number: date.day,
            outside_month: date.month != month_cursor.month,
            available: day.present?
          }.merge(day || {})
        end
      }

      month_cursor = month_cursor.next_month.beginning_of_month
    end

    months
  end

  def monday_first_abbr_day_names
    I18n.t("date.abbr_day_names", default: Date::ABBR_DAYNAMES).rotate(1)
  end

  def admin_nav_link_to(name, path, active: nil, **options)
    is_active = active.nil? ? current_page?(path) : active
    classes = [options.delete(:class), ("is-active" if is_active)].compact.join(" ")
    options["aria-current"] = "page" if is_active
    link_to(name, path, **options.merge(class: classes))
  end

  def admin_dashboard_entry_path
    remembered_path = session[:last_admin_path].to_s
    return admin_root_path unless remembered_path.start_with?("/admin")

    remembered_path
  end

  def header_account_summary
    if admin_signed_in?
      {
        eyebrow: t("ui.site_header.account_eyebrow", default: "Signed in"),
        name: current_admin.display_name,
        detail: current_admin.email
      }
    elsif user_signed_in?
      {
        eyebrow: t("ui.site_header.account_eyebrow", default: "Signed in"),
        name: header_user_display_name(current_user),
        detail: current_user.email
      }
    end
  end

  def marketing_wordmark_tag(class_name: nil, alt: nil, decorative: false, variant: :default, **options)
    return theme_aware_marketing_wordmark_tag(class_name:, alt:, decorative:, **options) if variant.to_sym == :theme_aware

    image_options = image_options_with_intrinsic_dimensions(
      marketing_wordmark_asset_name(variant),
      **options.merge(
        alt: decorative ? "" : (alt.presence || t("gotthekeys.gotthekeys", default: "got the keys")),
        class: ["marketing-wordmark", class_name].compact.join(" ")
      )
    )

    if decorative
      image_options[:aria] = { hidden: true }
      image_options[:role] = "presentation"
    end

    image_tag(marketing_wordmark_asset_name(variant), **image_options)
  end

  def theme_preference_storage_key
    "gotthekeys-theme-preference"
  end

  def theme_preference_options
    [
      [t("ui.theme_toggle.options.system", default: "System"), "system"],
      [t("ui.theme_toggle.options.light", default: "Light"), "light"],
      [t("ui.theme_toggle.options.dark", default: "Dark"), "dark"]
    ]
  end

  def theme_preference_bootstrap_script
    <<~JS
      (() => {
        const storageKey = #{theme_preference_storage_key.to_json};
        const validPreferences = new Set(["light", "dark", "system"]);
        let preference = "system";

        try {
          const storedPreference = window.localStorage.getItem(storageKey);
          if (validPreferences.has(storedPreference)) preference = storedPreference;
        } catch (_error) {
        }

        const prefersDark = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
        const resolvedTheme = preference === "system" ? (prefersDark ? "dark" : "light") : preference;

        document.documentElement.dataset.themePreference = preference;
        document.documentElement.dataset.theme = resolvedTheme;
        document.documentElement.style.colorScheme = resolvedTheme;
      })();
    JS
  end

  def async_stylesheet_include_tag(source, **options)
    preload_options = options.except(:media).merge(rel: "preload", as: "style")
    stylesheet_options = options.merge(media: "all")

    safe_join(
      [
        tag.link(**path_to_stylesheet(source).yield_self { |href| preload_options.merge(href:) }),
        tag.link(**path_to_stylesheet(source).yield_self { |href| stylesheet_options.merge(rel: "stylesheet", href:) }),
        content_tag(:noscript, stylesheet_link_tag(source, **options))
      ],
      "\n"
    )
  end

  def async_external_stylesheet_tag(href, **options)
    preload_options = options.except(:media).merge(rel: "preload", as: "style", href:)
    stylesheet_options = options.merge(rel: "stylesheet", href:, media: "all")

    safe_join(
      [
        tag.link(**preload_options),
        tag.link(**stylesheet_options),
        content_tag(:noscript, tag.link(**options.merge(rel: "stylesheet", href:)))
      ],
      "\n"
    )
  end

  def marketing_wordmark_asset_name(variant)
    case variant.to_sym
    when :dark
      "gotthekeys-wordmark-green-dark.svg"
    else
      "gotthekeys-wordmark-green.svg"
    end
  end

  def pixel_density_image_tag(source, retina_source: nil, **options)
    raise ArgumentError, "pixel_density_image_tag requires an explicit alt: (use \"\" for decorative images)" unless options.key?(:alt)

    image_options = image_options_with_intrinsic_dimensions(source, **options)
    image_options[:decoding] ||= "async"

    if retina_source.present?
      image_options[:srcset] = [
        "#{path_to_image(source)} 1x",
        "#{path_to_image(retina_source)} 2x"
      ].join(", ")
    end

    image_tag(source, **image_options)
  end

  def native_validation_messages
    {
      invalid: t("ui.validation.invalid"),
      required: t("ui.validation.required"),
      option_required: t("ui.validation.option_required"),
      checkbox_required: t("ui.validation.checkbox_required"),
      email: t("ui.validation.email"),
      url: t("ui.validation.url"),
      too_short: t("ui.validation.too_short", min: "__MIN__"),
      too_long: t("ui.validation.too_long", max: "__MAX__"),
      pattern: t("ui.validation.pattern"),
      number: t("ui.validation.number"),
      range_underflow: t("ui.validation.range_underflow", min: "__MIN__"),
      range_overflow: t("ui.validation.range_overflow", max: "__MAX__"),
      step: t("ui.validation.step")
    }
  end

  # Builds the HTML options for a form control so errors and hints are exposed to assistive technology.
  #
  # * `hint_id:` — id of a visible hint paragraph (see `form_hint_tag`) that is appended to `aria-describedby`.
  # * Caller-supplied `aria: { describedby: }` values are preserved and the error id is appended, never replaced.
  def form_control_options(object, attribute, classes: nil, hint_id: nil, **options)
    has_error = object.present? && object.errors[attribute].present?
    merged_classes = [classes, ("is-invalid-input" if has_error)].compact.join(" ").presence
    aria = options.delete(:aria).to_h.transform_keys(&:to_sym)

    described_by = [aria.delete(:describedby), hint_id].flatten.compact.map(&:to_s).flat_map(&:split)
    described_by << field_error_id(object, attribute) if has_error

    aria[:invalid] = true if has_error
    aria[:describedby] = described_by.uniq.join(" ") if described_by.any?

    options[:class] = merged_classes if merged_classes.present?
    options[:aria] = aria if aria.present?
    options
  end

  # Conventional id for a field's hint paragraph so views can pair `form_hint_tag` with `form_control_options(hint_id:)`.
  def field_hint_id(object, attribute)
    "#{object.model_name.singular}_#{attribute}_hint"
  end

  # Renders a visible hint paragraph that a control can reference via `aria-describedby`.
  def form_hint_tag(id, text = nil, classes: "form-hint", **options, &block)
    content = block_given? ? capture(&block) : text
    content_tag(:p, content, id: id, class: classes, **options)
  end

  # Label text with a visible "(required)" marker so the requirement is conveyed to everyone, not only via the attribute.
  def required_label(text)
    safe_join([text, " ", content_tag(:span, t("ui.forms.required_marker"), class: "form-label__requirement")])
  end

  # Label text with a visible "(optional)" marker.
  def optional_label(text)
    safe_join([text, " ", content_tag(:span, t("ui.forms.optional_marker"), class: "form-label__requirement form-label__requirement--optional")])
  end

  # Visually hidden text announcing that a link opens in a new tab. Append inside the link content.
  def new_tab_hint
    content_tag(:span, " #{t('ui.common.opens_in_new_tab')}", class: "show-for-sr")
  end

  def form_label_options(object, attribute, classes: nil, **options)
    has_error = object.present? && object.errors[attribute].present?
    merged_classes = [classes, ("is-invalid-label" if has_error)].compact.join(" ").presence
    options[:class] = merged_classes if merged_classes.present?
    options
  end

  def field_error_messages(object, attribute)
    return if object.blank? || object.errors[attribute].blank?

    content_tag(
      :p,
      object.errors.full_messages_for(attribute).to_sentence,
      class: "form-error is-visible",
      id: field_error_id(object, attribute)
    )
  end

  def field_error_id(object, attribute)
    "#{object.model_name.singular}_#{attribute}_error"
  end

  def header_user_display_name(user)
    names = [user.first_name, user.last_name].filter_map { |value| value.to_s.strip.presence }.map(&:capitalize)
    names.join(" ").presence || t("ui.site_header.member_account_name", default: "Member account")
  end

  private

  def generated_meta_description
    default_description = I18n.t(
      admin_namespace? ? "ui.seo.defaults.admin" : "ui.seo.defaults.public",
      default: admin_namespace? ?
        "Manage property listings, customers, enquiries, bookings, and operations in the GotTheKeys admin area." :
        "Browse property listings, save searches, and book viewings with GotTheKeys."
    ).to_s.squish

    title_text = page_title_text
    return default_description if title_text.blank?
    return default_description if title_text == t("gotthekeys.gotthekeys", default: "got the keys")

    "#{title_text}. #{default_description}".squish
  end

  def page_title_text
    strip_tags(page_title.to_s).squish
  end

  def admin_namespace?
    controller_path.start_with?("admin/")
  end

  def default_meta_robots_content
    return "noindex, nofollow" if admin_namespace? || auth_meta_page?
    return "noindex, follow" if paginated_catalogue_page?
    return "index, follow" if public_indexing_enabled?

    "noindex, nofollow"
  end

  def public_indexing_enabled?
    return boolean_config_value(ENV["PUBLIC_INDEXING_ENABLED"]) if ENV.key?("PUBLIC_INDEXING_ENABLED")
    return boolean_config_value(ENV["ALLOW_INDEXING"]) if ENV.key?("ALLOW_INDEXING")

    boolean_config_value(Rails.configuration.x.got_the_keys.public_indexing_enabled)
  end

  def canonical_query_parameters
    return {} if request.blank?

    request.query_parameters.slice(*CATALOGUE_CANONICAL_QUERY_KEYS).reject { |_key, value| value.blank? }
  end

  def canonical_request_path
    return properties_path if catalogue_index_page? && controller_path == "searches"

    request.path
  end

  def auth_meta_page?
    AUTH_META_CONTROLLERS.include?(controller_path)
  end

  def catalogue_index_page?
    CATALOGUE_META_CONTROLLERS.include?(controller_path) && action_name == "index"
  end

  def paginated_catalogue_page?
    catalogue_index_page? && request.present? && request.query_parameters["page"].to_i > 1
  end

  def boolean_config_value(value)
    ActiveModel::Type::Boolean.new.cast(value)
  end

  def image_options_with_intrinsic_dimensions(source, **options)
    dimensions = intrinsic_image_dimensions_for(source)
    return options if dimensions.blank?

    width, height = dimensions
    normalized_options = options.dup

    if normalized_options[:width].present? && normalized_options[:height].blank?
      normalized_options[:height] = scaled_dimension(normalized_options[:width], width, height)
    elsif normalized_options[:height].present? && normalized_options[:width].blank?
      normalized_options[:width] = scaled_dimension(normalized_options[:height], height, width)
    else
      normalized_options[:width] ||= width
      normalized_options[:height] ||= height
    end

    normalized_options
  end

  def intrinsic_image_dimensions_for(source)
    normalized_source = source.to_s.sub(%r{\A/}, "")
    return IMAGE_INTRINSIC_DIMENSIONS[normalized_source] if IMAGE_INTRINSIC_DIMENSIONS.key?(normalized_source)
    return [453, 302] if normalized_source.start_with?("properties/") && normalized_source.end_with?(".webp")

    nil
  end

  def scaled_dimension(value, original_from, original_to)
    (value.to_f * original_to / original_from).round
  end

  def theme_aware_marketing_wordmark_tag(class_name:, alt:, decorative:, **options)
    alt_text = alt.presence || t("gotthekeys.gotthekeys", default: "got the keys")

    wrapper_options = {
      class: "marketing-wordmark-stack marketing-wordmark-stack--theme-aware"
    }

    if decorative
      wrapper_options[:aria] = { hidden: true }
      wrapper_options[:role] = "presentation"
    else
      wrapper_options[:"aria-label"] = alt_text
      wrapper_options[:role] = "img"
    end

    image_options = image_options_with_intrinsic_dimensions(
      marketing_wordmark_asset_name(:default),
      **options.merge(
        alt: "",
        aria: { hidden: true },
        role: "presentation"
      )
    )

    light_wordmark = image_tag(
      marketing_wordmark_asset_name(:default),
      **image_options.merge(class: ["marketing-wordmark", class_name, "marketing-wordmark__asset", "marketing-wordmark__asset--light"].compact.join(" "))
    )
    dark_wordmark = image_tag(
      marketing_wordmark_asset_name(:dark),
      **image_options.merge(class: ["marketing-wordmark", class_name, "marketing-wordmark__asset", "marketing-wordmark__asset--dark"].compact.join(" "))
    )

    tag.span(safe_join([light_wordmark, dark_wordmark]), **wrapper_options)
  end

end
