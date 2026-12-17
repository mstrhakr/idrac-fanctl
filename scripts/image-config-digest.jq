(if type == "array" then
  [.[] | select(.Descriptor.platform.os == "linux" and .Descriptor.platform.architecture == "amd64")]
  | if length == 1 then .[0] else error("expected exactly one linux/amd64 image manifest") end
elif type == "object" then .
else error("unexpected manifest format")
end)
| (.OCIManifest.config.digest // .SchemaV2Manifest.config.digest)
| if type == "string" and test("^sha256:[0-9a-f]{64}$") then .
  else error("missing or invalid image config digest")
  end
