"use client";

import Script from "next/script";
import { useEffect, useRef } from "react";

const JEJU_CENTER = { lat: 33.4996, lng: 126.5312 };
const DEFAULT_ZOOM = 10;

type NaverMapProps = {
  center?: { lat: number; lng: number };
  zoom?: number;
  className?: string;
};

export default function NaverMap({
  center = JEJU_CENTER,
  zoom = DEFAULT_ZOOM,
  className,
}: NaverMapProps) {
  const mapRef = useRef<HTMLDivElement>(null);
  const mapInstance = useRef<naver.maps.Map | null>(null);

  const initMap = () => {
    if (!window.naver?.maps || !mapRef.current || mapInstance.current) return;

    mapInstance.current = new naver.maps.Map(mapRef.current, {
      center: new naver.maps.LatLng(center.lat, center.lng),
      zoom,
      zoomControl: true,
    });
  };

  useEffect(() => {
    if (window.naver?.maps) {
      initMap();
    }

    const mapElement = mapRef.current;
    if (!mapElement) {
      return () => {
        mapInstance.current?.destroy();
        mapInstance.current = null;
      };
    }

    const resizeObserver = new ResizeObserver(() => {
      if (mapInstance.current) {
        naver.maps.Event.trigger(mapInstance.current, "resize");
      }
    });
    resizeObserver.observe(mapElement);

    return () => {
      resizeObserver.disconnect();
      mapInstance.current?.destroy();
      mapInstance.current = null;
    };
  }, [center.lat, center.lng, zoom]);

  const clientId = process.env.NEXT_PUBLIC_NAVER_MAP_CLIENT_ID;

  if (!clientId) {
    return (
      <div className="flex h-full items-center justify-center text-sm text-neutral-500">
        네이버 지도 Client ID가 설정되지 않았습니다.
      </div>
    );
  }

  return (
    <>
      <Script
        strategy="afterInteractive"
        src={`https://oapi.map.naver.com/openapi/v3/maps.js?ncpKeyId=${clientId}`}
        onReady={initMap}
      />
      <div ref={mapRef} className={className ?? "h-full min-h-0 w-full flex-1"} />
    </>
  );
}
