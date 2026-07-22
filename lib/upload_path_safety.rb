require "pathname"

# Resolves a stored relative upload path without allowing it to escape its
# designated directory. Existing paths are also checked after following
# symlinks so a link inside the upload tree cannot point outside it.
module UploadPathSafety
  module_function

  def confined_path(root:, relative_path:, must_exist: false)
    root = Pathname.new(root).expand_path
    candidate = root.join(relative_path.to_s).expand_path
    return unless descendant?(candidate, root)
    return candidate unless must_exist
    return unless candidate.exist?

    resolved_root = root.realpath
    resolved_candidate = candidate.realpath
    return unless descendant?(resolved_candidate, resolved_root)

    candidate
  rescue Errno::ENOENT, Errno::EACCES
    nil
  end

  def safe_relative_path?(path)
    value = path.to_s
    return false if value.blank? || Pathname.new(value).absolute?

    Pathname.new(value).each_filename.none? { |segment| segment == ".." }
  rescue ArgumentError
    false
  end

  def descendant?(candidate, root)
    candidate == root || candidate.to_s.start_with?("#{root}#{File::SEPARATOR}")
  end
  private_class_method :descendant?
end
