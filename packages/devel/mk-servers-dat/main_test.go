package main

import (
	"bytes"
	"encoding/base64"
	"os"
	"path/filepath"
	"testing"
)

func TestEncodeServersDat(t *testing.T) {
	icon := filepath.Join(t.TempDir(), "icon.png")
	if err := os.WriteFile(icon, []byte{0x89, 'P', 'N', 'G'}, 0o644); err != nil {
		t.Fatal(err)
	}

	got, err := encodeServersDat([]Server{
		{
			Name:                       "SMP",
			IP:                         "play.example.org",
			ResourcePack:               "enabled",
			Hidden:                     true,
			ViaFabricPlusForcedVersion: "1.8.x",
			IconPath:                   icon,
		},
		{Name: "Creative", IP: "build.example.org"},
	})
	if err != nil {
		t.Fatal(err)
	}

	wantPrefix := []byte{
		10, 0, 0,
		9, 0, 7, 's', 'e', 'r', 'v', 'e', 'r', 's', 10, 0, 0, 0, 2,
	}
	if !bytes.HasPrefix(got, wantPrefix) {
		t.Fatalf("unexpected NBT header: %x", got[:min(len(got), 24)])
	}
	if !bytes.Contains(got, []byte("viafabricplus_forcedversion")) || !bytes.Contains(got, []byte("1.8.x")) {
		t.Fatalf("viafabricplus_forcedversion missing from NBT output")
	}
	if !bytes.Contains(got, []byte(base64.StdEncoding.EncodeToString([]byte{0x89, 'P', 'N', 'G'}))) {
		t.Fatalf("encoded icon missing from NBT output")
	}
	if got[len(got)-1] != 0 || got[len(got)-2] != 0 {
		t.Fatalf("expected compound + root TAG_End bytes at tail: %x", got[len(got)-4:])
	}
}

func TestEncodeServersDatValidation(t *testing.T) {
	if _, err := encodeServersDat([]Server{{Name: "OnlyName"}}); err == nil {
		t.Fatal("expected error for missing ip")
	}
	if _, err := encodeServersDat([]Server{{Name: "A", IP: "b", ResourcePack: "bogus"}}); err == nil {
		t.Fatal("expected error for invalid resourcePack")
	}
}
