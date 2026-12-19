import type { Metadata } from "next";
import type { ReactNode } from "react";
import { Providers } from "./providers";
import "./globals.css";

export const metadata: Metadata = {
  title: "Crowdfunding tokenizado de pases | Prototipo",
  description: "Prototipo académico (CEIA, FIUBA): crowdfunding tokenizado para la compra de pases de jugadores, en Base Sepolia.",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="es">
      <body>
        <Providers>{children}</Providers>
      </body>
    </html>
  );
}
