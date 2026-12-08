package main

import (
	"bytes"
	"encoding/binary"
	"flag"
	"log"
	"net"
	"os"
	"os/signal"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

type pendingEntry struct {
	clientAddr *net.UDPAddr
	origTxID   uint16
	isFlash    bool
	ednsSize   uint16
	createdAt  int64
}

type poolSlot struct {
	conn    *net.UDPConn
	mu      sync.Mutex
	nextID  uint16
	pending map[uint16]pendingEntry
}

type backendPool struct {
	name      string
	isFlash   bool
	slots     []*poolSlot
	rr        uint64
	timeoutNs int64
	frontConn *net.UDPConn
}

func newBackendPool(name, targetAddr string, poolSize int, timeout time.Duration, isFlash bool, frontConn *net.UDPConn) (*backendPool, error) {
	udpAddr, err := net.ResolveUDPAddr("udp", targetAddr)
	if err != nil {
		return nil, err
	}
	if poolSize < 1 {
		poolSize = 16
	}
	p := &backendPool{
		name:      name,
		isFlash:   isFlash,
		slots:     make([]*poolSlot, 0, poolSize),
		timeoutNs: timeout.Nanoseconds(),
		frontConn: frontConn,
	}
	for i := 0; i < poolSize; i++ {
		c, err := net.DialUDP("udp", nil, udpAddr)
		if err != nil {
			p.close()
			return nil, err
		}
		_ = c.SetReadBuffer(4 * 1024 * 1024)
		_ = c.SetWriteBuffer(4 * 1024 * 1024)
		slot := &poolSlot{
			conn:    c,
			pending: make(map[uint16]pendingEntry, 128),
		}
		p.slots = append(p.slots, slot)
		go p.readLoop(slot)
	}
	return p, nil
}

func (p *backendPool) close() {
	for _, s := range p.slots {
		if s.conn != nil {
			_ = s.conn.Close()
		}
	}
}

func (p *backendPool) forward(pkt []byte, clientAddr *net.UDPAddr, ednsSize uint16) {
	if len(pkt) < 12 || len(p.slots) == 0 {
		return
	}
	idx := atomic.AddUint64(&p.rr, 1) % uint64(len(p.slots))
	slot := p.slots[idx]

	out := make([]byte, len(pkt))
	copy(out, pkt)
	origTxID := binary.BigEndian.Uint16(out[0:2])
	now := time.Now().UnixNano()

	slot.mu.Lock()
	var txID uint16
	for tries := 0; tries < 64; tries++ {
		slot.nextID++
		cand := slot.nextID
		if prev, exists := slot.pending[cand]; !exists || (now-prev.createdAt) > p.timeoutNs {
			txID = cand
			break
		}
	}
	slot.pending[txID] = pendingEntry{
		clientAddr: clientAddr,
		origTxID:   origTxID,
		isFlash:    p.isFlash,
		ednsSize:   ednsSize,
		createdAt:  now,
	}
	if len(slot.pending) > 1024 || txID%512 == 0 {
		cutoff := now - p.timeoutNs
		for k, v := range slot.pending {
			if v.createdAt < cutoff {
				delete(slot.pending, k)
			}
		}
	}
	slot.mu.Unlock()

	binary.BigEndian.PutUint16(out[0:2], txID)
	_, _ = slot.conn.Write(out)
}

func (p *backendPool) readLoop(slot *poolSlot) {
	buf := make([]byte, 65535)
	for {
		n, err := slot.conn.Read(buf)
		if err != nil {
			return
		}
		if n < 12 {
			continue
		}

		respTxID := binary.BigEndian.Uint16(buf[0:2])
		now := time.Now().UnixNano()

		slot.mu.Lock()
		entry, ok := slot.pending[respTxID]
		if ok {
			delete(slot.pending, respTxID)
		}
		slot.mu.Unlock()

		if !ok || (now-entry.createdAt) > p.timeoutNs || entry.clientAddr == nil {
			continue
		}

		resp := make([]byte, n)
		copy(resp, buf[:n])
		binary.BigEndian.PutUint16(resp[0:2], entry.origTxID)

		if entry.isFlash {
			resp = normalizeFlashDnsResponse(resp)
			if entry.ednsSize > 0 && !hasOPT(resp) {
				resp = appendEDNS(resp, entry.ednsSize)
			}
		}

		_, _ = p.frontConn.WriteToUDP(resp, entry.clientAddr)
	}
}

func skipDNSName(pkt []byte, off int) (int, bool) {
	n := len(pkt)
	steps := 0
	for off < n && steps < 128 {
		steps++
		l := pkt[off]
		if l == 0 {
			return off + 1, true
		}
		if l&0xC0 == 0xC0 {
			if off+2 > n {
				return 0, false
			}
			return off + 2, true
		}
		if l&0xC0 != 0 {
			return 0, false
		}
		off += 1 + int(l)
		if off > n {
			return 0, false
		}
	}
	return 0, false
}

func extractQName(pkt []byte) (string, int, bool) {
	if len(pkt) < 13 {
		return "", 0, false
	}
	qd := binary.BigEndian.Uint16(pkt[4:6])
	if qd == 0 {
		return "", 0, false
	}
	off := 12
	var b strings.Builder
	for off < len(pkt) {
		l := pkt[off]
		if l == 0 {
			return b.String(), off + 1, true
		}
		if l&0xC0 != 0 {
			return "", 0, false
		}
		off++
		if off+int(l) > len(pkt) {
			return "", 0, false
		}
		if b.Len() > 0 {
			b.WriteByte('.')
		}
		for i := 0; i < int(l); i++ {
			ch := pkt[off+i]
			if ch >= 'A' && ch <= 'Z' {
				ch += 'a' - 'A'
			}
			b.WriteByte(ch)
		}
		off += int(l)
	}
	return "", 0, false
}

func isFlashDomain(qname string, flashDomains []string) bool {
	q := strings.TrimSuffix(strings.ToLower(strings.TrimSpace(qname)), ".")
	if q == "" {
		return false
	}
	for _, dom := range flashDomains {
		if q == dom || strings.HasSuffix(q, "."+dom) {
			return true
		}
	}
	if len(flashDomains) == 0 {
		return q == "f" || strings.HasPrefix(q, "f.") || strings.Contains(q, ".f.")
	}
	return false
}

func skipRR(pkt []byte, off int) (int, uint16, uint16, int, bool) {
	nameEnd, ok := skipDNSName(pkt, off)
	if !ok || nameEnd+10 > len(pkt) {
		return 0, 0, 0, 0, false
	}
	rrType := binary.BigEndian.Uint16(pkt[nameEnd : nameEnd+2])
	rrClass := binary.BigEndian.Uint16(pkt[nameEnd+2 : nameEnd+4])
	rdlen := int(binary.BigEndian.Uint16(pkt[nameEnd+8 : nameEnd+10]))
	rrEnd := nameEnd + 10 + rdlen
	if rrEnd > len(pkt) {
		return 0, 0, 0, 0, false
	}
	return rrEnd, rrType, rrClass, nameEnd, true
}

func stripEDNS(pkt []byte) ([]byte, uint16) {
	if len(pkt) < 12 {
		return pkt, 0
	}
	qd := int(binary.BigEndian.Uint16(pkt[4:6]))
	an := int(binary.BigEndian.Uint16(pkt[6:8]))
	ns := int(binary.BigEndian.Uint16(pkt[8:10]))
	ar := int(binary.BigEndian.Uint16(pkt[10:12]))
	if ar == 0 {
		return pkt, 0
	}

	off := 12
	for i := 0; i < qd; i++ {
		end, ok := skipDNSName(pkt, off)
		if !ok || end+4 > len(pkt) {
			return pkt, 0
		}
		off = end + 4
	}
	for i := 0; i < an+ns; i++ {
		end, _, _, _, ok := skipRR(pkt, off)
		if !ok {
			return pkt, 0
		}
		off = end
	}

	for i := 0; i < ar; i++ {
		rrStart := off
		rrEnd, rrType, rrClass, _, ok := skipRR(pkt, off)
		if !ok {
			return pkt, 0
		}
		if rrType == 41 {
			ednsSize := rrClass
			if ednsSize < 512 {
				ednsSize = 1232
			}
			out := make([]byte, 0, len(pkt)-(rrEnd-rrStart))
			out = append(out, pkt[:rrStart]...)
			out = append(out, pkt[rrEnd:]...)
			binary.BigEndian.PutUint16(out[10:12], uint16(ar-1))
			return out, ednsSize
		}
		off = rrEnd
	}
	return pkt, 0
}

func hasOPT(pkt []byte) bool {
	if len(pkt) < 12 {
		return false
	}
	qd := int(binary.BigEndian.Uint16(pkt[4:6]))
	an := int(binary.BigEndian.Uint16(pkt[6:8]))
	ns := int(binary.BigEndian.Uint16(pkt[8:10]))
	ar := int(binary.BigEndian.Uint16(pkt[10:12]))
	if ar == 0 {
		return false
	}
	off := 12
	for i := 0; i < qd; i++ {
		end, ok := skipDNSName(pkt, off)
		if !ok || end+4 > len(pkt) {
			return false
		}
		off = end + 4
	}
	for i := 0; i < an+ns; i++ {
		end, _, _, _, ok := skipRR(pkt, off)
		if !ok {
			return false
		}
		off = end
	}
	for i := 0; i < ar; i++ {
		end, rrType, _, _, ok := skipRR(pkt, off)
		if !ok {
			return false
		}
		if rrType == 41 {
			return true
		}
		off = end
	}
	return false
}

func normalizeFlashDnsResponse(pkt []byte) []byte {
	if len(pkt) < 12 {
		return pkt
	}
	// RFC 1035: AA=1 (autoritativo), RA=0, AD=0, CD=0
	pkt[2] |= 0x04
	pkt[3] &^= (0x80 | 0x20 | 0x10)

	qd := int(binary.BigEndian.Uint16(pkt[4:6]))
	an := int(binary.BigEndian.Uint16(pkt[6:8]))
	ns := int(binary.BigEndian.Uint16(pkt[8:10]))
	ar := int(binary.BigEndian.Uint16(pkt[10:12]))
	if qd != 1 || an == 0 || ns != 0 || ar != 0 {
		return pkt
	}

	qnameEnd, ok := skipDNSName(pkt, 12)
	if !ok || qnameEnd+4 > len(pkt) {
		return pkt
	}
	qnameLen := qnameEnd - 12
	if qnameLen <= 2 {
		return pkt
	}
	qnameBytes := pkt[12:qnameEnd]

	// Solo comprimir NAMEs de respuestas que coincidan exactamente con el QNAME
	// y no tengan punteros posteriores que pudieran desplazarse.
	off := qnameEnd + 4
	out := make([]byte, 0, len(pkt))
	out = append(out, pkt[:off]...)

	for i := 0; i < an; i++ {
		if off >= len(pkt) {
			return pkt
		}
		// Si ya usa puntero de compresión, abortar compresión adicional para evitar corromper offsets
		if pkt[off]&0xC0 != 0 {
			return pkt
		}
		nameEnd, ok := skipDNSName(pkt, off)
		if !ok || nameEnd+10 > len(pkt) {
			return pkt
		}
		rrType := binary.BigEndian.Uint16(pkt[nameEnd : nameEnd+2])
		rdlen := int(binary.BigEndian.Uint16(pkt[nameEnd+8 : nameEnd+10]))
		rrEnd := nameEnd + 10 + rdlen
		if rrEnd > len(pkt) {
			return pkt
		}
		// Solo TXT (16), A (1), AAAA (28), NULL (10) garantizan RDATA sin punteros internos
		if rrType != 16 && rrType != 1 && rrType != 28 && rrType != 10 {
			return pkt
		}
		if nameEnd-off == qnameLen && bytes.Equal(pkt[off:nameEnd], qnameBytes) {
			out = append(out, 0xC0, 0x0C)
		} else {
			out = append(out, pkt[off:nameEnd]...)
		}
		out = append(out, pkt[nameEnd:rrEnd]...)
		off = rrEnd
	}
	if off < len(pkt) {
		out = append(out, pkt[off:]...)
	}
	return out
}

func appendEDNS(pkt []byte, ednsSize uint16) []byte {
	if len(pkt) < 12 {
		return pkt
	}
	if ednsSize < 512 {
		ednsSize = 1232
	}
	ar := binary.BigEndian.Uint16(pkt[10:12])
	out := make([]byte, len(pkt)+11)
	copy(out, pkt)
	binary.BigEndian.PutUint16(out[10:12], ar+1)
	p := len(pkt)
	out[p] = 0x00
	binary.BigEndian.PutUint16(out[p+1:p+3], 41)
	binary.BigEndian.PutUint16(out[p+3:p+5], ednsSize)
	// extended RCODE=0, version=0, DO=0, Z=0, RDLEN=0
	return out
}

func parseDomainList(raw string) []string {
	if strings.TrimSpace(raw) == "" {
		return nil
	}
	parts := strings.Split(raw, ",")
	out := make([]string, 0, len(parts))
	for _, p := range parts {
		d := strings.TrimSuffix(strings.ToLower(strings.TrimSpace(p)), ".")
		if d != "" {
			out = append(out, d)
		}
	}
	return out
}

func main() {
	listenAddr := flag.String("listen", ":5355", "UDP listen address")
	slowAddr := flag.String("slow", "127.0.0.1:5300", "SlowDNS (dnstt-server) UDP backend")
	flashAddr := flag.String("flash", "127.0.0.1:5302", "FlashDNS (masterdnsvpn-server) UDP backend")
	flashDomainsRaw := flag.String("flash-domains", "", "Comma-separated FlashDNS domains (e.g. f.dns.example.com)")
	poolSize := flag.Int("pool", 32, "Fixed UDP socket pool size per backend")
	timeout := flag.Duration("timeout", 15*time.Second, "Pending transaction timeout")
	flag.Parse()

	flashDomains := parseDomainList(*flashDomainsRaw)

	laddr, err := net.ResolveUDPAddr("udp", *listenAddr)
	if err != nil {
		log.Fatalf("invalid listen address %q: %v", *listenAddr, err)
	}
	frontConn, err := net.ListenUDP("udp", laddr)
	if err != nil {
		log.Fatalf("listen udp %q failed: %v", *listenAddr, err)
	}
	defer frontConn.Close()
	_ = frontConn.SetReadBuffer(8 * 1024 * 1024)
	_ = frontConn.SetWriteBuffer(8 * 1024 * 1024)

	slowPool, err := newBackendPool("slow", *slowAddr, *poolSize, *timeout, false, frontConn)
	if err != nil {
		log.Fatalf("slow pool init failed: %v", err)
	}
	defer slowPool.close()

	flashPool, err := newBackendPool("flash", *flashAddr, *poolSize, *timeout, true, frontConn)
	if err != nil {
		log.Fatalf("flash pool init failed: %v", err)
	}
	defer flashPool.close()

	log.Printf("dns-demux listening=%s slow=%s flash=%s pool=%d flash_domains=%v",
		*listenAddr, *slowAddr, *flashAddr, *poolSize, flashDomains)

	var closing uint32
	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, syscall.SIGINT, syscall.SIGTERM)
	go func() {
		<-sigCh
		atomic.StoreUint32(&closing, 1)
		_ = frontConn.Close()
	}()

	buf := make([]byte, 65535)
	for {
		n, clientAddr, err := frontConn.ReadFromUDP(buf)
		if err != nil {
			if atomic.LoadUint32(&closing) == 1 {
				return
			}
			continue
		}
		if n < 12 {
			continue
		}
		pkt := buf[:n]
		qname, _, ok := extractQName(pkt)
		if ok && isFlashDomain(qname, flashDomains) {
			cleanPkt, ednsSize := stripEDNS(pkt)
			flashPool.forward(cleanPkt, clientAddr, ednsSize)
		} else {
			slowPool.forward(pkt, clientAddr, 0)
		}
	}
}
