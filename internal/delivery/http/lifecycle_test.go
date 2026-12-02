package http

import (
	"context"
	"errors"
	"net/http"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
	"github.com/tentens-tech/shared-lock/internal/config"
)

func testServerCfg() *config.ServerCfg {
	return &config.ServerCfg{
		Port: "0",
		Timeout: config.ServerTimeout{
			Read:     time.Second,
			Write:    time.Second,
			Idle:     time.Second,
			Shutdown: time.Second,
		},
	}
}

// A signal can arrive before the server goroutine calls Start: Shutdown must
// not panic, and a later Start must return immediately.
func TestShutdownBeforeStart(t *testing.T) {
	s := New(nil)
	s.Init(testServerCfg())

	require.NotPanics(t, func() {
		assert.NoError(t, s.Shutdown(context.Background()))
	})
	assert.ErrorIs(t, s.Start(), http.ErrServerClosed)
}

func TestShutdownAfterStart(t *testing.T) {
	s := New(nil)
	s.Init(testServerCfg())

	done := make(chan error, 1)
	go func() { done <- s.Start() }()

	// Shutdown may race with Start; either way Start must end with ErrServerClosed.
	time.Sleep(50 * time.Millisecond)
	require.NoError(t, s.Shutdown(context.Background()))

	select {
	case err := <-done:
		assert.True(t, errors.Is(err, http.ErrServerClosed), "Start returned %v", err)
	case <-time.After(5 * time.Second):
		t.Fatal("Start did not return after Shutdown")
	}
}
