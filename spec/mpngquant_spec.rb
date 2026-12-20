require "fileutils"
require "pathname"
require "tmpdir"

RSpec.describe Mpngquant do
  it "has a version number" do
    expect(Mpngquant::VERSION).not_to be nil
  end

  it "does something useful" do
    _, s = Mpngquant::Pngquant.optimize(infile: "./spec/test.png", force: nil, skip_if_larger: nil,
              ext: nil, quality: "50-80", speed: 3, nofs: nil,
              posterize: nil, strip: nil, verbose: nil)

    expect(s.exitstatus).to eq(0)
  end

  describe "Mpngquant::Pngquant.optimize" do
    let(:infile) { "./spec/test.png" }
    let(:png_signature) { "\x89PNG\r\n\x1A\n".b }

    def optimize(**options)
      Mpngquant::Pngquant.optimize(infile: infile, **options)
    end

    # The arguments and the keyword arguments passed to Open3.capture2
    def call_for(**options)
      call = nil
      status = instance_double(Process::Status, success?: false)
      allow(Open3).to receive(:capture2) do |*a, **k|
        call = [a, k]
        ["", status]
      end
      optimize(**options)
      call
    end

    # The arguments passed to pngquant
    def args_for(**options)
      call_for(**options).first
    end

    # Number of palette entries
    def palette_size(png)
      png = png.b
      png[png.index("PLTE".b) - 4, 4].unpack("N").first / 3
    end

    it "works without options" do
      o, s = optimize
      expect(s.exitstatus).to eq(0)
      expect(o.b).to start_with(png_signature)
    end

    {
      {skip_if_larger: true} => "--skip-if-larger",
      {nofs: true} => "--nofs",
      {strip: true} => "--strip",
      {transbug: true} => "--transbug",
      {quality: "50-80"} => "--quality=50-80",
      {speed: 3} => "--speed=3",
      {posterize: 4} => "--posterize=4",
      {floyd: 0.5} => "--floyd=0.5",
      {colors: 16} => "16",
      {map: "./spec/test.png"} => "--map=#{File.absolute_path("./spec/test.png")}"
    }.each do |options, arg|
      it "supports #{options.keys.first}" do
        o, s = optimize(**options)
        expect(s.exitstatus).to eq(0)
        expect(o.b).to start_with(png_signature)

        expect(args_for(**options)).to eq(["pngquant", arg, "-"])
      end
    end

    it "does not pass false options" do
      args = args_for(force: false, skip_if_larger: false, nofs: false, strip: false, verbose: false, transbug: false)
      expect(args).to eq(["pngquant", "-"])
    end

    it "limits the number of colors" do
      o, _ = optimize(colors: 16)
      expect(palette_size(o)).to be <= 16
    end

    it "returns exit status 99 when the quality is too low" do
      _, s = optimize(quality: "100-100", colors: 2)
      expect(s.exitstatus).to eq(99)
    end

    it "rejects invalid combinations" do
      expect { optimize(force: true) }.to raise_error(ArgumentError)
      expect { optimize(verbose: true) }.to raise_error(ArgumentError)
      expect { optimize(output: "a.png", ext: "-b.png") }.to raise_error(ArgumentError)
      expect { optimize(nofs: true, floyd: 1) }.to raise_error(ArgumentError)
    end

    context "when writing to a file" do
      around do |example|
        Dir.mktmpdir do |dir|
          # Dir.pwd resolves symbolic links, and the temporary directory of macOS is one.
          @dir = File.realpath(dir)
          FileUtils.cp("./spec/test.png", File.join(dir, "in.png"))
          example.run
        end
      end

      let(:infile) { File.join(@dir, "in.png") }
      let(:out) { File.join(@dir, "out.png") }

      it "writes to output" do
        _, s = optimize(output: out)
        expect(s.exitstatus).to eq(0)
        expect(File.binread(out)).to start_with(png_signature)
      end

      it "writes next to infile with ext" do
        _, s = optimize(ext: "-new.png")
        expect(s.exitstatus).to eq(0)
        expect(File.binread(File.join(@dir, "in-new.png"))).to start_with(png_signature)
      end

      it "overwrites an existing file only with force" do
        File.write(out, "old")

        _, s = optimize(output: out)
        expect(s.exitstatus).not_to eq(0)
        expect(File.read(out)).to eq("old")

        _, s = optimize(output: out, force: true)
        expect(s.exitstatus).to eq(0)
        expect(File.binread(out)).to start_with(png_signature)
      end

      it "accepts verbose" do
        _, s = optimize(output: out, verbose: true)
        expect(s.exitstatus).to eq(0)
        expect(File.binread(out)).to start_with(png_signature)
      end

      it "returns no image" do
        o, _ = optimize(output: out)
        expect(o).to eq("")
      end

      it "passes absolute paths to pngquant" do
        Dir.chdir(@dir) do
          args = args_for(infile: "in.png", output: "out.png", force: true, verbose: true)
          expect(args[0..2]).to eq(["pngquant", "--force", "--verbose"])
          expect(args[3]).to match(%r{\A--output=/.+/out\.png\z})
          expect(args[4]).to eq(infile)
          expect(args.length).to eq(5)
        end
      end

      it "lets pngquant write into a private directory" do
        args = args_for(output: out)
        work = args[1].delete_prefix("--output=")
        expect(File.dirname(work)).not_to eq(@dir)
        expect(File.basename(work)).to eq("out.png")
        expect(args_for(ext: "-new.png")[1]).to match(%r{\A--output=/.+/in-new\.png\z})
      end

      it "names the file like pngquant with ext" do
        {"a.png" => "a-new.png", "b.PNG" => "b-new.png", "c.dat" => "c.dat-new.png", "d.Png" => "d.Png-new.png", "e" => "e-new.png", ".png" => "-new.png"}.each do |name, expected|
          FileUtils.cp(infile, File.join(@dir, name))
          _, s = optimize(infile: File.join(@dir, name), ext: "-new.png")
          expect(s.exitstatus).to eq(0)
          expect(File.binread(File.join(@dir, expected))).to start_with(png_signature)
        end
      end

      it "leaves no temporary files" do
        optimize(output: out)
        optimize(output: out, force: true)
        optimize(output: out)
        optimize(ext: "-new.png", quality: "100-100", colors: 2)
        expect(Dir.children(@dir).sort).to eq(["in.png", "out.png"])
      end

      it "creates the file with the default permissions" do
        umask = File.umask(0o027)
        optimize(output: out)
        expect(File.stat(out).mode & 0o777).to eq(0o640)
        optimize(output: out, force: true)
        expect(File.stat(out).mode & 0o777).to eq(0o640)
      ensure
        File.umask(umask)
      end

      it "raises when the output file can't be written" do
        expect { optimize(output: File.join(@dir, "missing", "out.png")) }.to raise_error(Errno::ENOENT)
        expect { optimize(output: File.join(@dir, "missing", "out.png"), force: true) }.to raise_error(Errno::ENOENT)
      end

      context "with symbolic links" do
        let(:victim) { File.join(@dir, "victim") }

        before { File.write(victim, "victim") }

        it "does not follow a link at the temporary path of pngquant" do
          File.symlink(victim, "#{out}.tmp")
          File.symlink(victim, File.join(@dir, "in-new.png.tmp"))

          _, s = optimize(output: out)
          expect(s.exitstatus).to eq(0)
          _, s = optimize(output: out, force: true)
          expect(s.exitstatus).to eq(0)
          _, s = optimize(ext: "-new.png")
          expect(s.exitstatus).to eq(0)

          expect(File.read(victim)).to eq("victim")
          expect(File.binread(out)).to start_with(png_signature)
          expect(File.binread(File.join(@dir, "in-new.png"))).to start_with(png_signature)
        end

        it "does not write through a link at the output path" do
          File.symlink(victim, out)

          _, s = optimize(output: out)
          expect(s.success?).to be(false)
          expect(File.symlink?(out)).to be(true)
          expect(File.read(victim)).to eq("victim")
        end

        it "replaces a link at the output path with force" do
          File.symlink(victim, out)

          _, s = optimize(output: out, force: true)
          expect(s.exitstatus).to eq(0)
          expect(File.symlink?(out)).to be(false)
          expect(File.binread(out)).to start_with(png_signature)
          expect(File.read(victim)).to eq("victim")
        end

        it "does not create the target of a dangling link" do
          target = File.join(@dir, "dangling-target")
          File.symlink(target, out)

          _, s = optimize(output: out)
          expect(s.success?).to be(false)
          expect(File.exist?(target)).to be(false)
        end
      end

      it "accepts Pathname" do
        _, s = optimize(infile: Pathname(infile), output: Pathname(out), map: Pathname(infile))
        expect(s.exitstatus).to eq(0)
        expect(File.binread(out)).to start_with(png_signature)
      end

      it "does not overwrite infile with ext unless force is given" do
        original = File.binread(infile)

        _, s = optimize(ext: ".png")
        expect(s.exitstatus).not_to eq(0)
        expect(File.binread(infile)).to eq(original)

        _, s = optimize(ext: ".png", force: true)
        expect(s.exitstatus).to eq(0)
        expect(File.binread(infile)).not_to eq(original)
        expect(File.binread(infile)).to start_with(png_signature)
      end

      it "rejects ext with a path separator" do
        FileUtils.mkdir_p(File.join(@dir, "sub", "in"))
        FileUtils.cp(infile, File.join(@dir, "sub", "in.png"))

        expect { optimize(infile: File.join(@dir, "sub", "in.png"), ext: "/../../escaped.png") }.to raise_error(ArgumentError)
        expect { optimize(ext: "\\x.png") }.to raise_error(ArgumentError)
        expect(File.exist?(File.join(@dir, "escaped.png"))).to be(false)
      end

      it "does not write a file when the quality is too low" do
        _, s = optimize(output: out, quality: "100-100", colors: 2)
        expect(s.exitstatus).to eq(99)
        expect(File.exist?(out)).to be(false)
      end

      it "returns a failed status when infile does not exist" do
        _, s = optimize(infile: File.join(@dir, "missing.png"), output: out)
        expect(s.success?).to be(false)
        expect(File.exist?(out)).to be(false)
      end

      context "with an image that can't be made smaller" do
        let(:small) { File.join(@dir, "small.png") }

        before do
          o, _ = optimize(colors: 2)
          File.binwrite(small, o)
        end

        it "returns exit status 98 with skip_if_larger" do
          o, s = optimize(infile: small, skip_if_larger: true)
          expect(s.exitstatus).to eq(98)
          expect(o.b).to start_with(png_signature)
        end

        it "does not write a file with skip_if_larger" do
          _, s = optimize(infile: small, skip_if_larger: true, output: out)
          expect(s.exitstatus).to eq(98)
          expect(File.exist?(out)).to be(false)
        end
      end

      context "with unusual file names" do
        it "does not pass file names to a shell" do
          marker = File.join(@dir, "marker")
          name = File.join(@dir, "a b;$(touch marker)`touch marker`.png")
          FileUtils.cp(infile, name)

          Dir.chdir(@dir) do
            _, s = optimize(infile: name, output: "o ut;touch marker.png")
            expect(s.exitstatus).to eq(0)
            o, s = optimize(infile: name)
            expect(s.exitstatus).to eq(0)
            expect(o.b).to start_with(png_signature)
          end

          expect(File.binread(File.join(@dir, "o ut;touch marker.png"))).to start_with(png_signature)
          expect(File.exist?(marker)).to be(false)
        end

        it "does not run a command for infile starting with a pipe" do
          marker = File.join(@dir, "marker")

          Dir.chdir(@dir) do
            expect { optimize(infile: "| touch marker") }.to raise_error(Errno::ENOENT)
            _, s = optimize(infile: "| touch marker", output: "out.png")
            expect(s.success?).to be(false)
          end

          expect(File.exist?(marker)).to be(false)
        end

        it "does not treat file names starting with a dash as options" do
          Dir.chdir(@dir) do
            FileUtils.cp("in.png", "--force.png")

            o, s = optimize(infile: "--force.png")
            expect(s.exitstatus).to eq(0)
            expect(o.b).to start_with(png_signature)

            _, s = optimize(infile: "--force.png", output: "-")
            expect(s.exitstatus).to eq(0)
            expect(File.binread("-")).to start_with(png_signature)

            _, s = optimize(infile: "--force.png", map: "--force.png", output: "--verbose")
            expect(s.exitstatus).to eq(0)
            expect(File.binread("--verbose")).to start_with(png_signature)
          end
        end
      end
    end

    context "when returning the image" do
      it "reads infile as binary and passes it to the standard input" do
        args, kwargs = call_for(quality: "50-80")
        expect(args.last).to eq("-")
        expect(kwargs[:stdin_data].encoding).to eq(Encoding::BINARY)
        expect(kwargs[:stdin_data]).to eq(File.binread(infile))
      end

      it "returns the same image as pngquant" do
        expected = IO.popen(["pngquant", "--speed=3", "16", "-"], "r+b") do |io|
          io.write(File.binread(infile))
          io.close_write
          io.read
        end

        o, _ = optimize(speed: 3, colors: 16)
        expect(o.b).to eq(expected)
      end

      it "returns the original image when the quality is too low" do
        o, s = optimize(quality: "100-100", colors: 2)
        expect(s.exitstatus).to eq(99)
        expect(o.b).to start_with(png_signature)
      end

      it "passes all options in one call" do
        args = args_for(skip_if_larger: true, nofs: true, strip: true, transbug: true,
          quality: "50-80", speed: 3, posterize: 2, colors: 64, map: infile)
        expect(args).to eq(["pngquant", "--skip-if-larger", "--nofs", "--strip", "--transbug",
          "--quality=50-80", "--speed=3", "--posterize=2", "--map=#{File.absolute_path(infile)}", "64", "-"])
      end

      it "accepts numbers given as strings" do
        args = args_for(speed: "3", posterize: "2", floyd: "0.5", colors: "64")
        expect(args).to eq(["pngquant", "--speed=3", "--posterize=2", "--floyd=0.5", "64", "-"])
      end

      it "accepts floyd: 0 together with nofs: false" do
        expect(args_for(nofs: false, floyd: 0)).to eq(["pngquant", "--floyd=0.0", "-"])
      end

      it "passes a value as one argument" do
        expect(args_for(infile: "./spec/test.png", map: "./spec/a b --force.png").length).to eq(3)
      end

      it "does not accept options in a value" do
        expect { optimize(quality: "50 --force") }.to raise_error(ArgumentError)
        expect { optimize(quality: "50\n--force") }.to raise_error(ArgumentError)
      end

      it "accepts every form of quality" do
        {"80" => "80", 80 => "80", "-80" => "-80", "50-" => "50-", "0-100" => "0-100"}.each do |quality, arg|
          expect(args_for(quality: quality)).to eq(["pngquant", "--quality=#{arg}", "-"])
        end
      end

      it "accepts the limits of the ranges" do
        expect(args_for(speed: 1, posterize: 0, floyd: 0, colors: 2)).to eq(["pngquant", "--speed=1", "--posterize=0", "--floyd=0.0", "2", "-"])
        expect(args_for(speed: 11, posterize: 4, floyd: 1, colors: 256)).to eq(["pngquant", "--speed=11", "--posterize=4", "--floyd=1.0", "256", "-"])
      end

      it "raises for values that are not numbers" do
        expect { optimize(speed: "fast") }.to raise_error(ArgumentError)
        expect { optimize(posterize: "x") }.to raise_error(ArgumentError)
        expect { optimize(colors: "many") }.to raise_error(ArgumentError)
        expect { optimize(floyd: "full") }.to raise_error(ArgumentError)
      end

      it "raises when infile does not exist" do
        expect { optimize(infile: "./spec/missing.png") }.to raise_error(Errno::ENOENT)
      end

      {
        "colors below 2" => {colors: 1},
        "colors above 256" => {colors: 257},
        "negative colors" => {colors: -5},
        "speed above 11" => {speed: 12},
        "posterize above 4" => {posterize: 9},
        "floyd above 1" => {floyd: 2},
        "quality that is not a range" => {quality: "abc"},
        "speed below 1" => {speed: 0},
        "negative posterize" => {posterize: -1},
        "negative floyd" => {floyd: -0.1},
        "floyd that is not a number" => {floyd: Float::NAN},
        "quality above 100" => {quality: "50-101"},
        "quality without numbers" => {quality: "-"},
        "empty quality" => {quality: ""},
        "colors that wrap around in pngquant" => {colors: 2**32 + 16},
        "posterize that wraps around in pngquant" => {posterize: 2**32 + 1},
        "quality that wraps around in pngquant" => {quality: "4294967346-4294967376"}
      }.each do |name, options|
        it "raises for #{name}" do
          expect(Open3).not_to receive(:capture2)
          expect { optimize(**options) }.to raise_error(ArgumentError)
        end
      end

      it "returns a failed status when min is above max in quality" do
        o, s = optimize(quality: "80-50")
        expect(s.success?).to be(false)
        expect(o).to eq("")
      end

      it "returns a failed status for a file that is not a PNG" do
        o, s = optimize(infile: __FILE__)
        expect(s.success?).to be(false)
        expect(o).to eq("")
      end
    end
  end

  describe "Mpngquant::Pngquant.supported?" do
    it "is true when pngquant exists" do
      expect(Mpngquant::Pngquant.supported?).to be(true)
    end

    it "is false when pngquant fails" do
      Dir.mktmpdir do |dir|
        path = ENV["PATH"]
        command = File.join(dir, "pngquant")
        File.write(command, "#!/bin/sh\nexit 1\n")
        File.chmod(0o755, command)
        ENV["PATH"] = dir
        expect(Mpngquant::Pngquant.supported?).to be(false)
      ensure
        ENV["PATH"] = path
      end
    end

    it "is false when pngquant does not exist" do
      path = ENV["PATH"]
      ENV["PATH"] = Dir.mktmpdir
      expect(Mpngquant::Pngquant.supported?).to be(false)
    ensure
      FileUtils.rmdir(ENV["PATH"]) unless ENV["PATH"] == path
      ENV["PATH"] = path
    end
  end
end
