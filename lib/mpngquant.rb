require "mpngquant/version"
require "pathname"
require "open3"

module Mpngquant
  class Error < StandardError; end

  class Pngquant
    class << self
      # Whether pngquant exists or not?
      # @return [Boolean] true if "pngquant" exists and runs, false otherwise
      def supported?
        _, s = Open3.capture2("pngquant", "--version")
        s.success?
      rescue SystemCallError
        false
      end

      # Optimize a PNG image with pngquant.
      #
      # Without +output+ and +ext+, the optimized image is returned as a String.
      # With either of them, pngquant writes the image to a file instead.
      #
      # @param infile [String, Pathname] input PNG file
      # @param force [Boolean] overwrite existing files (requires output or ext)
      # @param skip_if_larger [Boolean] only keep the result if it is small enough (exit status 98 if not)
      # @param ext [String] suffix of the output file, which is written next to infile (no path separators)
      # @param quality [String, Integer] "min-max" (0-100, exit status 99 if below min)
      # @param speed [Integer] 1 (slow) to 11 (fast)
      # @param nofs [Boolean] disable Floyd-Steinberg dithering
      # @param posterize [Integer] number of least significant bits to truncate (0-4)
      # @param strip [Boolean] remove optional metadata
      # @param verbose [Boolean] print status messages (requires output or ext)
      # @param colors [Integer] maximum number of colors (2-256)
      # @param floyd [Numeric] dithering level (0-1)
      # @param output [String, Pathname] output file
      # @param map [String, Pathname] PNG file whose palette is used
      # @param transbug [Boolean] put the fully transparent color last in the palette
      # @return [Array(String, Process::Status)] standard output and exit status of pngquant
      # @raise [ArgumentError] if the options can't be combined
      def optimize(infile:, force: nil, skip_if_larger: nil,
        ext: nil, quality: nil, speed: nil, nofs: nil,
        posterize: nil, strip: nil, verbose: nil,
        colors: nil, floyd: nil, output: nil, map: nil, transbug: nil)
        to_file = !(output.nil? && ext.nil?)

        raise ArgumentError, "output and ext can't be used together" if output && ext
        raise ArgumentError, "nofs and floyd can't be used together" if nofs && floyd
        # A separator would let ext point to a directory other than the one of infile.
        raise ArgumentError, "ext can't contain a path separator" if ext && ext.to_s.match?(%r{[/\\]})
        raise ArgumentError, "force requires output or ext" if force && !to_file
        # pngquant 3 prints status messages to stdout, which would corrupt the returned image.
        raise ArgumentError, "verbose requires output or ext" if verbose && !to_file

        args = ["pngquant"]
        args << "--force" if force
        args << "--skip-if-larger" if skip_if_larger
        args << "--nofs" if nofs
        args << "--strip" if strip
        args << "--verbose" if verbose
        args << "--transbug" if transbug
        args << "--quality=#{quality}" unless quality.nil?
        args << "--speed=#{Integer(speed)}" unless speed.nil?
        args << "--posterize=#{Integer(posterize)}" unless posterize.nil?
        args << "--floyd=#{Float(floyd)}" unless floyd.nil?
        args << "--ext=#{ext}" unless ext.nil?
        # Absolute paths keep names such as "-" or "16" from being parsed as arguments.
        args << "--output=#{File.absolute_path(output)}" unless output.nil?
        args << "--map=#{File.absolute_path(map)}" unless map.nil?
        args << Integer(colors).to_s unless colors.nil?

        if to_file
          Open3.capture2(*args, File.absolute_path(infile))
        else
          Open3.capture2(*args, "-", stdin_data: File.binread(infile))
        end
      end
    end
  end
end
