package main

import (
	"bytes"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"os"
	"unicode/utf16"
)

const (
	tagEnd      = 0
	tagByte     = 1
	tagString   = 8
	tagList     = 9
	tagCompound = 10
)

type Server struct {
	Name                       string `json:"name"`
	IP                         string `json:"ip"`
	ResourcePack               string `json:"resourcePack"` // "prompt" (default), "enabled", "disabled"
	Hidden                     bool   `json:"hidden"`
	IconPath                   string `json:"iconPath"`
	ViaFabricPlusForcedVersion string `json:"viaFabricPlusForcedVersion"`
}

func writeString(buf *bytes.Buffer, s string) error {
	if len(s) > 0xffff {
		return fmt.Errorf("NBT string too long (%d bytes)", len(s))
	}
	// Java's modified UTF-8 encodes NUL and each UTF-16 surrogate separately.
	encoded := make([]byte, 0, len(s))
	for _, unit := range utf16.Encode([]rune(s)) {
		switch {
		case unit > 0 && unit <= 0x7f:
			encoded = append(encoded, byte(unit))
		case unit <= 0x7ff:
			encoded = append(encoded, 0xc0|byte(unit>>6), 0x80|byte(unit&0x3f))
		default:
			encoded = append(encoded, 0xe0|byte(unit>>12), 0x80|byte(unit>>6&0x3f), 0x80|byte(unit&0x3f))
		}
	}
	if len(encoded) > 0xffff {
		return fmt.Errorf("NBT string too long (%d bytes)", len(encoded))
	}
	_ = binary.Write(buf, binary.BigEndian, uint16(len(encoded)))
	buf.Write(encoded)
	return nil
}

func writeTagString(buf *bytes.Buffer, name, val string) error {
	buf.WriteByte(tagString)
	if err := writeString(buf, name); err != nil {
		return err
	}
	return writeString(buf, val)
}

func writeTagByte(buf *bytes.Buffer, name string, val byte) error {
	buf.WriteByte(tagByte)
	if err := writeString(buf, name); err != nil {
		return err
	}
	buf.WriteByte(val)
	return nil
}

func encodeServersDat(servers []Server) ([]byte, error) {
	var buf bytes.Buffer
	// Root TAG_Compound with empty name
	buf.WriteByte(tagCompound)
	_ = writeString(&buf, "")

	// TAG_List "servers" of TAG_Compound
	buf.WriteByte(tagList)
	_ = writeString(&buf, "servers")
	buf.WriteByte(tagCompound)
	_ = binary.Write(&buf, binary.BigEndian, int32(len(servers)))

	for i, s := range servers {
		if s.Name == "" || s.IP == "" {
			return nil, fmt.Errorf("server[%d]: name and ip are required", i)
		}
		if err := writeTagString(&buf, "name", s.Name); err != nil {
			return nil, err
		}
		if err := writeTagString(&buf, "ip", s.IP); err != nil {
			return nil, err
		}
		switch s.ResourcePack {
		case "", "prompt":
		case "enabled":
			_ = writeTagByte(&buf, "acceptTextures", 1)
		case "disabled":
			_ = writeTagByte(&buf, "acceptTextures", 0)
		default:
			return nil, fmt.Errorf("server[%d]: invalid resourcePack %q", i, s.ResourcePack)
		}
		if s.Hidden {
			_ = writeTagByte(&buf, "hidden", 1)
		} else {
			_ = writeTagByte(&buf, "hidden", 0)
		}
		if s.ViaFabricPlusForcedVersion != "" {
			if err := writeTagString(&buf, "viafabricplus_forcedversion", s.ViaFabricPlusForcedVersion); err != nil {
				return nil, err
			}
		}
		if s.IconPath != "" {
			raw, err := os.ReadFile(s.IconPath)
			if err != nil {
				return nil, fmt.Errorf("server[%d]: read icon %q: %w", i, s.IconPath, err)
			}
			if err := writeTagString(&buf, "icon", base64.StdEncoding.EncodeToString(raw)); err != nil {
				return nil, err
			}
		}
		buf.WriteByte(tagEnd)
	}

	buf.WriteByte(tagEnd)
	return buf.Bytes(), nil
}

func main() {
	if len(os.Args) != 3 {
		fmt.Fprintf(os.Stderr, "usage: %s <servers.json> <servers.dat>\n", os.Args[0])
		os.Exit(2)
	}
	data, err := os.ReadFile(os.Args[1])
	if err != nil {
		fmt.Fprintf(os.Stderr, "read input: %v\n", err)
		os.Exit(1)
	}
	var servers []Server
	if err := json.Unmarshal(data, &servers); err != nil {
		fmt.Fprintf(os.Stderr, "parse json: %v\n", err)
		os.Exit(1)
	}
	nbt, err := encodeServersDat(servers)
	if err != nil {
		fmt.Fprintf(os.Stderr, "encode nbt: %v\n", err)
		os.Exit(1)
	}
	if err := os.WriteFile(os.Args[2], nbt, 0o644); err != nil {
		fmt.Fprintf(os.Stderr, "write output: %v\n", err)
		os.Exit(1)
	}
}
