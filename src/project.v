/*
 * Copyright (c) 2024 Tiny Tapeout LTD
 * SPDX-License-Identifier: Apache-2.0
 * Author: Uri Shaked
 * Modified for two bouncing logos with mutual collision (shared ROM)
 */

`default_nettype none

parameter LOGO_SIZE = 128;
parameter DISPLAY_WIDTH = 640;
parameter DISPLAY_HEIGHT = 480;

module tt_um_limyeodi_wahoo (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);

  wire hsync, vsync, video_active;
  wire [9:0] pix_x, pix_y;
  reg [1:0] R, G, B;

  wire cfg_tile = ui_in[0];

  assign uo_out  = {hsync, B[0], G[0], R[0], vsync, B[1], G[1], R[1]};
  assign uio_out = 0;
  assign uio_oe  = 0;
  wire _unused_ok = &{ena, ui_in[7:1], uio_in};

  reg [9:0] prev_y;

  hvsync_generator vga_sync_gen (
      .clk(clk),
      .reset(~rst_n),
      .hsync(hsync),
      .vsync(vsync),
      .display_on(video_active),
      .hpos(pix_x),
      .vpos(pix_y)
  );

  // --- Logo 1 ---
  reg [9:0] logo1_left, logo1_top;
  reg dir1_x, dir1_y;
  reg [2:0] color1_index;
  wire [5:0] color1;
  wire [9:0] x1 = pix_x - logo1_left;
  wire [9:0] y1 = pix_y - logo1_top;
  wire logo1_hit = cfg_tile || (x1[9:7] == 0 && y1[9:7] == 0);
  palette pal1 (.color_index(color1_index), .rrggbb(color1));

  // --- Logo 2 ---
  reg [9:0] logo2_left, logo2_top;
  reg dir2_x, dir2_y;
  reg [2:0] color2_index;
  wire [5:0] color2;
  wire [9:0] x2 = pix_x - logo2_left;
  wire [9:0] y2 = pix_y - logo2_top;
  wire logo2_hit = cfg_tile || (x2[9:7] == 0 && y2[9:7] == 0);
  palette pal2 (.color_index(color2_index), .rrggbb(color2));

  // Shared ROM (muxed address – logo 2 has priority)
  wire [6:0] rom_x = logo2_hit ? x2[6:0] : x1[6:0];
  wire [6:0] rom_y = logo2_hit ? y2[6:0] : y1[6:0];
  wire pixel_value;

  bitmap_rom rom (
      .x(rom_x),
      .y(rom_y),
      .pixel(pixel_value)
  );

  // Collision detection helpers (module scope)
  wire signed [10:0] dx = $signed({1'b0, logo1_left}) - $signed({1'b0, logo2_left});
  wire signed [10:0] dy = $signed({1'b0, logo1_top})  - $signed({1'b0, logo2_top});

  wire overlap_x = (logo1_left < logo2_left + LOGO_SIZE) && (logo1_left + LOGO_SIZE > logo2_left);
  wire overlap_y = (logo1_top  < logo2_top  + LOGO_SIZE) && (logo1_top  + LOGO_SIZE > logo2_top);

  wire approaching_x = (dir1_x != dir2_x) && ((dx > 0 && !dir1_x) || (dx < 0 && dir1_x));
  wire approaching_y = (dir1_y != dir2_y) && ((dy > 0 && !dir1_y) || (dy < 0 && dir1_y));

  // RGB output – logo 2 has priority on overlap
  always @(posedge clk) begin
    if (~rst_n) begin
      R <= 0; G <= 0; B <= 0;
    end else begin
      R <= 0; G <= 0; B <= 0;
      if (video_active) begin
        if (logo2_hit && pixel_value) begin
          R <= color2[5:4]; G <= color2[3:2]; B <= color2[1:0];
        end else if (logo1_hit && pixel_value) begin
          R <= color1[5:4]; G <= color1[3:2]; B <= color1[1:0];
        end
      end
    end
  end

  // Bouncing + collision logic (once per frame)
  always @(posedge clk) begin
    if (~rst_n) begin
      logo1_left <= 100; logo1_top <= 100;
      dir1_x <= 1; dir1_y <= 0;
      color1_index <= 0;

      logo2_left <= 300; logo2_top <= 200;
      dir2_x <= 0; dir2_y <= 1;
      color2_index <= 3;
    end else begin
      prev_y <= pix_y;
      if (pix_y == 0 && prev_y != pix_y) begin
        // Move both
        logo1_left <= logo1_left + (dir1_x ? 1 : -1);
        logo1_top  <= logo1_top  + (dir1_y ? 1 : -1);
        logo2_left <= logo2_left + (dir2_x ? 1 : -1);
        logo2_top  <= logo2_top  + (dir2_y ? 1 : -1);

        // Wall bounces for logo 1
        if (logo1_left - 1 == 0 && !dir1_x) begin
          dir1_x <= 1;
          color1_index <= color1_index + 1;
        end
        if (logo1_left + 1 == DISPLAY_WIDTH - LOGO_SIZE && dir1_x) begin
          dir1_x <= 0;
          color1_index <= color1_index + 1;
        end
        if (logo1_top - 1 == 0 && !dir1_y) begin
          dir1_y <= 1;
          color1_index <= color1_index + 1;
        end
        if (logo1_top + 1 == DISPLAY_HEIGHT - LOGO_SIZE && dir1_y) begin
          dir1_y <= 0;
          color1_index <= color1_index + 1;
        end

        // Wall bounces for logo 2
        if (logo2_left - 1 == 0 && !dir2_x) begin
          dir2_x <= 1;
          color2_index <= color2_index + 1;
        end
        if (logo2_left + 1 == DISPLAY_WIDTH - LOGO_SIZE && dir2_x) begin
          dir2_x <= 0;
          color2_index <= color2_index + 1;
        end
        if (logo2_top - 1 == 0 && !dir2_y) begin
          dir2_y <= 1;
          color2_index <= color2_index + 1;
        end
        if (logo2_top + 1 == DISPLAY_HEIGHT - LOGO_SIZE && dir2_y) begin
          dir2_y <= 0;
          color2_index <= color2_index + 1;
        end

        // Mutual collision (AABB) – only respond when approaching
        if (overlap_x && overlap_y) begin
          if (approaching_x) begin
            dir1_x <= ~dir1_x;
            dir2_x <= ~dir2_x;
            // Nudge apart on X
            if (logo1_left < logo2_left)
              logo1_left <= logo1_left - 1;
            else
              logo2_left <= logo2_left - 1;
          end
          if (approaching_y) begin
            dir1_y <= ~dir1_y;
            dir2_y <= ~dir2_y;
            // Nudge apart on Y
            if (logo1_top < logo2_top)
              logo1_top <= logo1_top - 1;
            else
              logo2_top <= logo2_top - 1;
          end

          // Change color only on a real bounce
          if (approaching_x || approaching_y) begin
            color1_index <= color1_index + 1;
            color2_index <= color2_index + 1;
          end
        end
      end
    end
  end

endmodule