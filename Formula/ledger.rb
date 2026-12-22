class Ledger < Formula
  desc "Native artifact validation and durable protocol runtime"
  homepage "https://github.com/tkersey/skills-zig"
  version "1.12.3"
  license "MIT"

  if OS.mac?
    url "https://github.com/tkersey/skills-zig/releases/download/ledger-v#{version}/ledger-v#{version}-darwin-arm64.tar.gz"
    sha256 "ff1ab7950620ee0bf49becc44f65c9b85cd746a87e5ce2631a8eef49a254c973"
  else
    url "https://github.com/tkersey/skills-zig/releases/download/ledger-v#{version}/ledger-v#{version}-linux-x86_64.tar.gz"
    sha256 "44493b996e88dc38a4e81715c592f01e621a91a7091a0bcf47c0f47961741cbc"
  end

  on_macos do
    depends_on arch: :arm64
    depends_on macos: :sequoia
  end

  on_linux do
    depends_on arch: :x86_64
  end

  def install
    bin.install "ledger"
  end

  test do
    assert_equal version.to_s, shell_output("#{bin}/ledger --version").strip

    capabilities = JSON.parse(shell_output("#{bin}/ledger capabilities --format json"))
    assert_equal "ledger-capabilities/v1", capabilities.fetch("schema")
    assert_includes capabilities.fetch("artifact_abis"), "ledger-artifact-abi/v1"
    assert_includes capabilities.fetch("storage_adapters"), "event-log"

    (testpath/"definition.json").write <<~JSON
      {
        "schema":"ledger-artifact-definition/v1",
        "id":"tap/record","owner":"tap",
        "requires":{"abi":"ledger-artifact-abi/v1","operators":["enum","exact-object","scalar-type"]},
        "parameters":{},
        "inputs":{"record":{"codec":"json","max_bytes":1024}},
        "canonicalization":{},
        "shape":{"documents":{"record":{"object":"exact","fields":{
          "id":{"scalar":"string"},"status":{"enum":["open","closed"]}
        }}}},
        "constraints":{"laws":[]},"identity":{},
        "storage":{"kind":"pure"},"operations":{},"projections":{},
        "bounds":{"max_input_bytes":1024,"max_store_bytes":1024,"max_records":1,
          "max_output_bytes":1024,"max_diagnostics":8,"max_reducer_states":1}
      }
    JSON
    (testpath/"record.json").write %Q({"id":"record-1","status":"open"}\n)

    check_output = shell_output(
      "#{bin}/ledger definition check --definition #{testpath}/definition.json --format json",
    )
    check = JSON.parse(check_output)
    assert check.fetch("valid")
    assert check.fetch("passive")
    refute check.fetch("authority_granted")

    result_output = shell_output(
      "#{bin}/ledger validate --definition #{testpath}/definition.json " \
      "--input record=#{testpath}/record.json --format json",
    )
    result = JSON.parse(result_output)
    assert_equal "ledger-validation-result/v1", result.fetch("schema")
    assert result.fetch("valid")
    refute result.fetch("authority_granted")
    refute result.fetch("storage_mutated")
  end
end
