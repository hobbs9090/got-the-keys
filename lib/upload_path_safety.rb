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

  # True when relative_path lives under the folder a record owns, e.g.
  # "12/34/abc.jpg" for segments [12, 34]. Used so a record only ever deletes
  # files it wrote itself, never a path copied from another record.
  def within_folder?(relative_path, *segments)
    return false if segments.any?(&:blank?)

    prefix = "#{segments.map(&:to_s).join(File::SEPARATOR)}#{File::SEPARATOR}"
    safe_relative_path?(relative_path) && relative_path.to_s.start_with?(prefix)
  end

  # Web forms must upload files, not point a record at a file that is already
  # stored under /uploads/ (which may belong to someone else).
  def upload_reference?(value)
    value.to_s.strip.start_with?("/uploads/")
  end

  def descendant?(candidate, root)
    candidate == root || candidate.to_s.start_with?("#{root}#{File::SEPARATOR}")
  end
  private_class_method :descendant?
end
