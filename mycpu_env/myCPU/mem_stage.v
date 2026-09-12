`include "mycpu_head.v"

module MEM_stage(
    input wire clk,
    input wire reset,

    input wire ws_allowin,
    output wire ms_allowin,

    input  wire es_to_ms_valid,
    input  wire [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus,

    input  wire [31:0] data_sram_rdata,

    output wire ms_to_ws_valid,
    output wire [`MS_TO_WS_BUS_WD-1:0] ms_to_ws_bus,
    // to ID stage
    output wire [`MS_TO_DS_BUS_WD-1:0] ms_to_ds_bus
);
    reg ms_valid;
    wire ms_ready_go;
    reg [`ES_TO_MS_BUS_WD-1:0] es_to_ms_bus_r;

    assign ms_ready_go = 1'b1;
    assign ms_allowin = !ms_valid || ms_ready_go && ws_allowin;
    assign ms_to_ws_valid = ms_valid && ms_ready_go;

    always @(posedge clk)begin
        if(reset)begin
            ms_valid <= 1'b0;
        end
        else if(ms_allowin)begin
            ms_valid <= es_to_ms_valid;
        end
        if(es_to_ms_valid && ms_allowin)begin
            es_to_ms_bus_r <= es_to_ms_bus;
        end
    end

    wire        ms_res_from_mem;
    wire        ms_gr_we;
    wire [ 4:0] ms_dest;
    wire [31:0] ms_alu_result;
    wire [31:0] ms_pc;

    assign {
        ms_res_from_mem,
        ms_gr_we,
        ms_dest,
        ms_alu_result,
        ms_pc
        } = es_to_ms_bus_r;
    wire [31:0] ms_result;
    assign ms_result = ms_res_from_mem ? data_sram_rdata : ms_alu_result;
    //1+5+32+32
    assign ms_to_ws_bus = {
        ms_gr_we,
        ms_dest,
        ms_result,
        ms_pc
    };

    assign ms_to_ds_bus = {
        ms_valid && ms_gr_we,
        ms_dest,
        ms_result
    };
endmodule
