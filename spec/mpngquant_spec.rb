require "fileutils"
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

    # The arguments passed to pngquant
    def args_for(**options)
      args = nil
      allow(Open3).to receive(:capture2) { |*a, **_| args = a }
      optimize(**options)
      args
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
          @dir = dir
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
    end
  end
end
