package config

import (
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
)

func TestGetEnv(t *testing.T) {
	const key = "SHARED_LOCK_TEST_VALUE"

	t.Run("unset returns the default", func(t *testing.T) {
		assert.Equal(t, 5*time.Second, getEnv(key, 5*time.Second))
		assert.Equal(t, "def", getEnv(key, "def"))
	})

	tests := []struct {
		name  string
		value string
		got   func() any
		want  any
	}{
		{"string", "abc", func() any { return getEnv(key, "def") }, "abc"},
		{"int", "42", func() any { return getEnv(key, 1) }, 42},
		{"invalid int", "x", func() any { return getEnv(key, 1) }, 1},
		{"bool", "true", func() any { return getEnv(key, false) }, true},
		{"invalid bool", "maybe", func() any { return getEnv(key, false) }, false},
		{"duration", "30s", func() any { return getEnv(key, 10*time.Second) }, 30 * time.Second},
		{"duration in minutes", "2m", func() any { return getEnv(key, 10*time.Second) }, 2 * time.Minute},
		{"invalid duration", "30", func() any { return getEnv(key, 10*time.Second) }, 10 * time.Second},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			t.Setenv(key, tt.value)
			assert.Equal(t, tt.want, tt.got())
		})
	}
}

func TestNewConfigTimeouts(t *testing.T) {
	t.Setenv("SHARED_LOCK_SERVER_READ_TIMEOUT", "1s")
	t.Setenv("SHARED_LOCK_SERVER_WRITE_TIMEOUT", "2s")
	t.Setenv("SHARED_LOCK_SERVER_IDLE_TIMEOUT", "3m")
	t.Setenv("SHARED_LOCK_SERVER_SHUTDOWN_TIMEOUT", "4s")

	cfg := NewConfig()

	assert.Equal(t, ServerTimeout{
		Read:     time.Second,
		Write:    2 * time.Second,
		Idle:     3 * time.Minute,
		Shutdown: 4 * time.Second,
	}, cfg.Server.Timeout)
}
