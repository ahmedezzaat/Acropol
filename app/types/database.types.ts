// Hand-written to match supabase/migrations/*.sql exactly, in the shape
// `supabase gen types typescript` produces. Regenerate with that command
// instead of hand-editing once Docker (or a project link) is available —
// `supabase gen types typescript --db-url "$SUPABASE_DB_URL" --schema public`
// requires Docker in this CLI version, which wasn't available when this was
// written.

export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[];

export type Database = {
  public: {
    Tables: {
      profiles: {
        Row: {
          is_sales_agent: boolean;
          id: string;
          email: string;
          full_name: string | null;
          role_id: string | null;
          team_id: string | null;
          is_admin: boolean;
          is_active: boolean;
          can_login: boolean;
          is_technician: boolean;
          phone: string | null;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          is_sales_agent?: boolean;
          id: string;
          email: string;
          full_name?: string | null;
          role_id?: string | null;
          team_id?: string | null;
          is_admin?: boolean;
          is_active?: boolean;
          can_login?: boolean;
          is_technician?: boolean;
          phone?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          is_sales_agent?: boolean;
          id?: string;
          email?: string;
          full_name?: string | null;
          role_id?: string | null;
          team_id?: string | null;
          is_admin?: boolean;
          is_active?: boolean;
          can_login?: boolean;
          is_technician?: boolean;
          phone?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "profiles_role_id_fkey";
            columns: ["role_id"];
            isOneToOne: false;
            referencedRelation: "roles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "profiles_team_id_fkey";
            columns: ["team_id"];
            isOneToOne: false;
            referencedRelation: "teams";
            referencedColumns: ["id"];
          },
        ];
      };
      teams: {
        Row: {
          id: string;
          name: string;
          leader_id: string;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          leader_id: string;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          leader_id?: string;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "teams_leader_id_fkey";
            columns: ["leader_id"];
            isOneToOne: true;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      roles: {
        Row: {
          id: string;
          name: string;
          description: string | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          description?: string | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          description?: string | null;
          created_at?: string;
        };
        Relationships: [];
      };
      role_permissions: {
        Row: {
          id: string;
          role_id: string;
          module: string;
          action: string;
        };
        Insert: {
          id?: string;
          role_id: string;
          module: string;
          action: string;
        };
        Update: {
          id?: string;
          role_id?: string;
          module?: string;
          action?: string;
        };
        Relationships: [
          {
            foreignKeyName: "role_permissions_role_id_fkey";
            columns: ["role_id"];
            isOneToOne: false;
            referencedRelation: "roles";
            referencedColumns: ["id"];
          },
        ];
      };
      customers: {
        Row: {
          id: string;
          name: string;
          company: string | null;
          phone: string | null;
          extra_phones: string[];
          extra_phone_names: string[];
          email: string | null;
          address: string | null;
          converted_from_lead_id: string | null;
          assigned_to: string | null;
          cs_agent_id: string | null;
          area_id: string | null;
          customer_type: "individual" | "company";
          cs_pending: boolean;
          notes: string | null;
          category_id: string | null;
          created_by: string;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          company?: string | null;
          phone?: string | null;
          extra_phones?: string[];
          extra_phone_names?: string[];
          email?: string | null;
          address?: string | null;
          converted_from_lead_id?: string | null;
          assigned_to?: string | null;
          cs_agent_id?: string | null;
          area_id?: string | null;
          cs_pending?: boolean;
          notes?: string | null;
          category_id?: string | null;
          created_by?: string;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          company?: string | null;
          phone?: string | null;
          extra_phones?: string[];
          extra_phone_names?: string[];
          email?: string | null;
          address?: string | null;
          converted_from_lead_id?: string | null;
          assigned_to?: string | null;
          cs_agent_id?: string | null;
          area_id?: string | null;
          cs_pending?: boolean;
          notes?: string | null;
          category_id?: string | null;
          created_by?: string;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "customers_converted_from_lead_fkey";
            columns: ["converted_from_lead_id"];
            isOneToOne: false;
            referencedRelation: "leads";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "customers_assigned_to_fkey";
            columns: ["assigned_to"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "customers_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      leads: {
        Row: {
          id: string;
          name: string;
          phone: string | null;
          phone2: string | null;
          email: string | null;
          source: Database["public"]["Enums"]["lead_source"] | null;
          lead_type: Database["public"]["Enums"]["lead_type"];
          company_name: string | null;
          status: Database["public"]["Enums"]["lead_status"];
          notes: string | null;
          assigned_to: string | null;
          created_by: string | null;
          customer_id: string | null;
          category_id: string | null;
          area_id: string | null;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          phone?: string | null;
          phone2?: string | null;
          email?: string | null;
          source?: Database["public"]["Enums"]["lead_source"] | null;
          lead_type?: Database["public"]["Enums"]["lead_type"];
          company_name?: string | null;
          status?: Database["public"]["Enums"]["lead_status"];
          notes?: string | null;
          assigned_to?: string | null;
          created_by?: string;
          customer_id?: string | null;
          category_id?: string | null;
          area_id?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          phone?: string | null;
          phone2?: string | null;
          email?: string | null;
          source?: Database["public"]["Enums"]["lead_source"] | null;
          lead_type?: Database["public"]["Enums"]["lead_type"];
          company_name?: string | null;
          status?: Database["public"]["Enums"]["lead_status"];
          notes?: string | null;
          assigned_to?: string | null;
          created_by?: string;
          customer_id?: string | null;
          category_id?: string | null;
          area_id?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "leads_assigned_to_fkey";
            columns: ["assigned_to"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "leads_customer_id_fkey";
            columns: ["customer_id"];
            isOneToOne: false;
            referencedRelation: "customers";
            referencedColumns: ["id"];
          },
        ];
      };
      pipelines: {
        Row: {
          id: string;
          name: string;
          sort_order: number;
          created_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          sort_order?: number;
          created_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          sort_order?: number;
          created_at?: string;
        };
        Relationships: [];
      };
      pipeline_stages: {
        Row: {
          id: string;
          pipeline_id: string;
          name: string;
          sort_order: number;
          is_closed: boolean;
          reason_category: "archive" | "competitor" | null;
          sub_pipeline_id: string | null;
          update_every_days: number | null
          system_key: "new" | "won" | "competitor" | "archive" | "offer_sent" | null;
          max_stay_days: number | null;
          max_stay_hours: number | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          pipeline_id: string;
          name: string;
          sort_order?: number;
          is_closed?: boolean;
          reason_category?: "archive" | "competitor" | null;
          sub_pipeline_id?: string | null;
          update_every_days?: number | null
          system_key?: "new" | "won" | "competitor" | "archive" | "offer_sent" | null;
          max_stay_days?: number | null;
          max_stay_hours?: number | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          pipeline_id?: string;
          name?: string;
          sort_order?: number;
          is_closed?: boolean;
          reason_category?: "archive" | "competitor" | null;
          sub_pipeline_id?: string | null;
          update_every_days?: number | null
          system_key?: "new" | "won" | "competitor" | "archive" | "offer_sent" | null;
          max_stay_days?: number | null;
          max_stay_hours?: number | null;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "pipeline_stages_pipeline_id_fkey";
            columns: ["pipeline_id"];
            isOneToOne: false;
            referencedRelation: "pipelines";
            referencedColumns: ["id"];
          },
        ];
      };
      pipeline_stage_reasons: {
        Row: {
          id: string;
          pipeline_id: string;
          category: "archive" | "competitor";
          name: string;
          sort_order: number;
          created_at: string;
        };
        Insert: {
          id?: string;
          pipeline_id: string;
          category: "archive" | "competitor";
          name: string;
          sort_order?: number;
          created_at?: string;
        };
        Update: {
          id?: string;
          pipeline_id?: string;
          category?: "archive" | "competitor";
          name?: string;
          sort_order?: number;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "pipeline_stage_reasons_pipeline_id_fkey";
            columns: ["pipeline_id"];
            isOneToOne: false;
            referencedRelation: "pipelines";
            referencedColumns: ["id"];
          },
        ];
      };
      deals: {
        Row: {
          stage_entered_at: string;
          id: string;
          customer_id: string | null;
          lead_id: string | null;
          title: string;
          pipeline_id: string;
          stage_id: string;
          stage_reason_id: string | null;
          value: number | null;
          expected_close_date: string | null;
          assigned_to: string | null;
          created_by: string;
          created_at: string;
          updated_at: string;
          history_hidden_before: string | null;
          new_deal_email_sent_at: string | null;
        };
        Insert: {
          stage_entered_at?: string;
          id?: string;
          customer_id?: string | null;
          lead_id?: string | null;
          title: string;
          pipeline_id: string;
          stage_id: string;
          stage_reason_id?: string | null;
          value?: number | null;
          expected_close_date?: string | null;
          assigned_to?: string | null;
          created_by?: string;
          created_at?: string;
          updated_at?: string;
          history_hidden_before?: string | null;
          new_deal_email_sent_at?: string | null;
        };
        Update: {
          stage_entered_at?: string;
          id?: string;
          customer_id?: string | null;
          lead_id?: string | null;
          title?: string;
          pipeline_id?: string;
          stage_id?: string;
          stage_reason_id?: string | null;
          value?: number | null;
          expected_close_date?: string | null;
          assigned_to?: string | null;
          created_by?: string;
          created_at?: string;
          updated_at?: string;
          history_hidden_before?: string | null;
          new_deal_email_sent_at?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "deals_customer_id_fkey";
            columns: ["customer_id"];
            isOneToOne: false;
            referencedRelation: "customers";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "deals_lead_id_fkey";
            columns: ["lead_id"];
            isOneToOne: false;
            referencedRelation: "leads";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "deals_pipeline_id_fkey";
            columns: ["pipeline_id"];
            isOneToOne: false;
            referencedRelation: "pipelines";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "deals_stage_id_fkey";
            columns: ["stage_id"];
            isOneToOne: false;
            referencedRelation: "pipeline_stages";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "deals_stage_reason_id_fkey";
            columns: ["stage_reason_id"];
            isOneToOne: false;
            referencedRelation: "pipeline_stage_reasons";
            referencedColumns: ["id"];
          },
        ];
      };
      deal_activities: {
        Row: {
          id: string;
          deal_id: string;
          type: string;
          content: string | null;
          scheduled_at: string | null;
          completed_at: string | null;
          metadata: Json;
          created_by: string | null;
          created_at: string;
          reminder_count: number;
          last_reminded_at: string | null;
        };
        Insert: {
          id?: string;
          deal_id: string;
          type: string;
          content?: string | null;
          scheduled_at?: string | null;
          completed_at?: string | null;
          metadata?: Json;
          created_by?: string | null;
          created_at?: string;
          reminder_count?: number;
          last_reminded_at?: string | null;
        };
        Update: {
          id?: string;
          deal_id?: string;
          type?: string;
          content?: string | null;
          scheduled_at?: string | null;
          completed_at?: string | null;
          metadata?: Json;
          created_by?: string | null;
          created_at?: string;
          reminder_count?: number;
          last_reminded_at?: string | null;
        };
        Relationships: [
          {
            foreignKeyName: "deal_activities_deal_id_fkey";
            columns: ["deal_id"];
            isOneToOne: false;
            referencedRelation: "deals";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "deal_activities_created_by_fkey";
            columns: ["created_by"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      deal_attachments: {
        Row: {
          id: string;
          deal_id: string;
          file_name: string;
          storage_path: string;
          uploaded_by: string | null;
          work_item_id: string | null;
          from_work_pipeline_id: string | null;
          kind: string | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          deal_id: string;
          file_name: string;
          storage_path: string;
          uploaded_by?: string | null;
          work_item_id?: string | null;
          from_work_pipeline_id?: string | null;
          kind?: string | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          deal_id?: string;
          file_name?: string;
          storage_path?: string;
          uploaded_by?: string | null;
          work_item_id?: string | null;
          from_work_pipeline_id?: string | null;
          kind?: string | null;
          created_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "deal_attachments_deal_id_fkey";
            columns: ["deal_id"];
            isOneToOne: false;
            referencedRelation: "deals";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "deal_attachments_uploaded_by_fkey";
            columns: ["uploaded_by"];
            isOneToOne: false;
            referencedRelation: "profiles";
            referencedColumns: ["id"];
          },
        ];
      };
      wa_staff_messages: {
        Row: { id: number; user_id: string; digits: string; lead_id: string | null; customer_id: string | null; out: boolean; body: string; wa_message_id: string; media_path: string | null; media_type: string | null; media_name: string | null; sent_at: string };
        Insert: { id?: number; user_id?: string; digits?: string; lead_id?: string | null; customer_id?: string | null; out?: boolean; body?: string; wa_message_id?: string; media_path?: string | null; media_type?: string | null; media_name?: string | null; sent_at?: string };
        Update: { id?: number; user_id?: string; digits?: string; lead_id?: string | null; customer_id?: string | null; out?: boolean; body?: string; wa_message_id?: string; media_path?: string | null; media_type?: string | null; media_name?: string | null; sent_at?: string };
        Relationships: [];
      };
      activity_types: {
        Row: {
          id: string;
          key: string;
          name: string;
          icon: string;
          sort_order: number;
          created_at: string;
          require_next: boolean;
        };
        Insert: {
          id?: string;
          key: string;
          name: string;
          icon?: string;
          require_next?: boolean;
          sort_order?: number;
          created_at?: string;
        };
        Update: {
          id?: string;
          key?: string;
          name?: string;
          icon?: string;
          require_next?: boolean;
          sort_order?: number;
          created_at?: string;
        };
        Relationships: [];
      };
      api_keys: {
        Row: {
          id: string;
          name: string;
          key_prefix: string;
          key_hash: string;
          default_assignee_id: string | null;
          is_active: boolean;
          last_used_at: string | null;
          created_by: string | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          key_prefix: string;
          key_hash: string;
          default_assignee_id?: string | null;
          is_active?: boolean;
          last_used_at?: string | null;
          created_by?: string | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          key_prefix?: string;
          key_hash?: string;
          default_assignee_id?: string | null;
          is_active?: boolean;
          last_used_at?: string | null;
          created_by?: string | null;
          created_at?: string;
        };
        Relationships: [];
      };
      visit_types: {
        Row: {
          id: string;
          key: string;
          name: string;
          requires_deal: boolean;
          icon: string;
          sort_order: number;
          created_at: string;
        };
        Insert: {
          id?: string;
          key: string;
          name: string;
          requires_deal?: boolean;
          icon?: string;
          sort_order?: number;
          created_at?: string;
        };
        Update: {
          id?: string;
          key?: string;
          name?: string;
          requires_deal?: boolean;
          icon?: string;
          sort_order?: number;
          created_at?: string;
        };
        Relationships: [];
      };
      field_visits: {
        Row: {
          id: string;
          kind: string;
          deal_id: string | null;
          requested_by: string;
          visit_date: string;
          time_from: string;
          time_to: string;
          address: string;
          notes: string | null;
          status: "pending_leader" | "pending_final" | "approved" | "rejected" | "done" | "cancelled";
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          kind: string;
          deal_id: string | null;
          requested_by: string;
          visit_date: string;
          time_from: string;
          time_to: string;
          address: string;
          notes?: string | null;
          status?: "pending_leader" | "pending_final" | "approved" | "rejected" | "done" | "cancelled";
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          kind?: string;
          deal_id?: string | null;
          requested_by?: string;
          visit_date?: string;
          time_from?: string;
          time_to?: string;
          address?: string;
          notes?: string | null;
          status?: "pending_leader" | "pending_final" | "approved" | "rejected" | "done" | "cancelled";
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [];
      };
      field_visit_events: {
        Row: {
          id: string;
          visit_id: string;
          action: "submitted" | "leader_approved" | "approved" | "rejected" | "done" | "cancelled";
          actor_id: string | null;
          note: string | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          visit_id: string;
          action: "submitted" | "leader_approved" | "approved" | "rejected" | "done" | "cancelled";
          actor_id?: string | null;
          note?: string | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          visit_id?: string;
          action?: "submitted" | "leader_approved" | "approved" | "rejected" | "done" | "cancelled";
          actor_id?: string | null;
          note?: string | null;
          created_at?: string;
        };
        Relationships: [];
      };
      service_areas: {
        Row: { id: string; name: string; sort_order: number; created_at: string };
        Insert: { id?: string; name: string; sort_order?: number; created_at?: string };
        Update: { id?: string; name?: string; sort_order?: number; created_at?: string };
        Relationships: [];
      };
      customer_products: {
        Row: {
          id: string;
          customer_id: string;
          name: string;
          category_id: string | null;
          project_engineer: string | null;
          engineer_phone: string | null;
          contract_date: string | null;
          contract_code: string | null;
          quantity: number;
          contract_id: string | null;
          next_maintenance_at: string | null;
          next_maintenance_note: string | null;
          last_maintenance_on: string | null;
          sales_person_id: string | null;
          maintenance_declined_at: string | null;
          maintenance_confirmed_at: string | null;
          maintenance_confirmed_by: string | null;
          maintenance_confirm_note: string | null;
          maintenance_confirm_parts: Json | null;
          maintenance_confirm_fee: number | null;
          maintenance_confirm_discount: number | null;
          maintenance_confirm_tax_invoice: boolean;
          maintenance_technician_id: string | null;
          maintenance_assigned_at: string | null;
          deal_id: string | null;
          operation_date: string | null;
          warranty_status: string | null;
          warranty_details: string | null;
          payment_status: string | null;
          notes: string | null;
          pipeline_id: string;
          stage_id: string;
          created_by: string | null;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          customer_id: string;
          name: string;
          category_id?: string | null;
          project_engineer?: string | null;
          engineer_phone?: string | null;
          contract_date?: string | null;
          contract_code?: string | null;
          quantity?: number;
          contract_id?: string | null;
          next_maintenance_at?: string | null;
          next_maintenance_note?: string | null;
          last_maintenance_on?: string | null;
          sales_person_id?: string | null;
          maintenance_declined_at?: string | null;
          maintenance_confirmed_at?: string | null;
          maintenance_confirmed_by?: string | null;
          maintenance_confirm_note?: string | null;
          maintenance_confirm_parts?: Json | null;
          maintenance_confirm_fee?: number | null;
          maintenance_confirm_discount?: number | null;
          maintenance_confirm_tax_invoice?: boolean;
          maintenance_technician_id?: string | null;
          maintenance_assigned_at?: string | null;
          deal_id?: string | null;
          operation_date?: string | null;
          warranty_status?: string | null;
          warranty_details?: string | null;
          payment_status?: string | null;
          notes?: string | null;
          pipeline_id?: string;
          stage_id?: string;
          created_by?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          customer_id?: string;
          name?: string;
          category_id?: string | null;
          project_engineer?: string | null;
          engineer_phone?: string | null;
          contract_date?: string | null;
          contract_code?: string | null;
          quantity?: number;
          contract_id?: string | null;
          next_maintenance_at?: string | null;
          next_maintenance_note?: string | null;
          last_maintenance_on?: string | null;
          sales_person_id?: string | null;
          maintenance_declined_at?: string | null;
          maintenance_confirmed_at?: string | null;
          maintenance_confirmed_by?: string | null;
          maintenance_confirm_note?: string | null;
          maintenance_confirm_parts?: Json | null;
          maintenance_confirm_fee?: number | null;
          maintenance_confirm_discount?: number | null;
          maintenance_confirm_tax_invoice?: boolean;
          maintenance_technician_id?: string | null;
          maintenance_assigned_at?: string | null;
          deal_id?: string | null;
          operation_date?: string | null;
          warranty_status?: string | null;
          warranty_details?: string | null;
          payment_status?: string | null;
          notes?: string | null;
          pipeline_id?: string;
          stage_id?: string;
          created_by?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [];
      };
      cs_pipelines: {
        Row: { id: string; name: string; sort_order: number; created_at: string };
        Insert: { id?: string; name: string; sort_order?: number; created_at?: string };
        Update: { id?: string; name?: string; sort_order?: number; created_at?: string };
        Relationships: [];
      };
      cs_pipeline_stages: {
        Row: {
          id: string;
          pipeline_id: string;
          name: string;
          sort_order: number;
          is_final: boolean;
          require_date: boolean;
          max_stay_days: number | null;
          max_stay_hours: number | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          pipeline_id: string;
          name: string;
          sort_order?: number;
          is_final?: boolean;
          require_date?: boolean;
          max_stay_days?: number | null;
          max_stay_hours?: number | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          pipeline_id?: string;
          name?: string;
          sort_order?: number;
          is_final?: boolean;
          require_date?: boolean;
          max_stay_days?: number | null;
          max_stay_hours?: number | null;
          created_at?: string;
        };
        Relationships: [];
      };
      contracts: {
        Row: {
          id: string;
          customer_id: string;
          deal_id: string | null;
          code: string | null;
          signed_on: string | null;
          notes: string | null;
          created_by: string | null;
          created_at: string;
          sales_person_id: string | null;
          contract_no: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          customer_id: string;
          deal_id?: string | null;
          code?: string | null;
          signed_on?: string | null;
          notes?: string | null;
          created_by?: string | null;
          created_at?: string;
          sales_person_id?: string | null;
          contract_no?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          customer_id?: string;
          deal_id?: string | null;
          code?: string | null;
          signed_on?: string | null;
          notes?: string | null;
          created_by?: string | null;
          created_at?: string;
          sales_person_id?: string | null;
          contract_no?: string;
          updated_at?: string;
        };
        Relationships: [];
      };
      whatsapp_connections: {
        Row: {
          id: string;
          waba_id: string;
          phone_number_id: string;
          display_phone_number: string | null;
          verified_name: string | null;
          coexistence: boolean;
          access_token: string;
          subscribed: boolean;
          connected_by: string | null;
          connected_at: string;
        };
        Insert: {
          id?: string;
          waba_id: string;
          phone_number_id: string;
          display_phone_number?: string | null;
          verified_name?: string | null;
          coexistence?: boolean;
          access_token: string;
          subscribed?: boolean;
          connected_by?: string | null;
          connected_at?: string;
        };
        Update: {
          id?: string;
          waba_id?: string;
          phone_number_id?: string;
          display_phone_number?: string | null;
          verified_name?: string | null;
          coexistence?: boolean;
          access_token?: string;
          subscribed?: boolean;
          connected_by?: string | null;
          connected_at?: string;
        };
        Relationships: [];
      };
      maintenance_visits: {
        Row: { id: string; customer_id: string; visit_at: string | null; note: string | null; created_by: string | null; created_at: string };
        Insert: { id?: string; customer_id: string; visit_at?: string | null; note?: string | null; created_by?: string | null; created_at?: string };
        Update: { id?: string; customer_id?: string; visit_at?: string | null; note?: string | null; created_by?: string | null; created_at?: string };
        Relationships: [];
      };
      area_visit_costs: {
        Row: {
          area_id: string;
          cost: number;
          updated_by: string | null;
          updated_at: string;
        };
        Insert: {
          area_id: string;
          cost: number;
          updated_by?: string | null;
          updated_at?: string;
        };
        Update: {
          area_id?: string;
          cost?: number;
          updated_by?: string | null;
          updated_at?: string;
        };
        Relationships: [];
      };
      maintenance_used_parts: {
        Row: { id: string; log_id: string; spare_part_id: string | null; name: string; unit_price: number; quantity: number };
        Insert: { id?: string; log_id: string; spare_part_id?: string | null; name: string; unit_price: number; quantity: number };
        Update: { id?: string; log_id?: string; spare_part_id?: string | null; name?: string; unit_price?: number; quantity?: number };
        Relationships: [];
      };
      work_pipelines: {
        Row: { id: string; name: string; sort_order: number; created_at: string };
        Insert: { id?: string; name: string; sort_order?: number; created_at?: string };
        Update: { id?: string; name?: string; sort_order?: number; created_at?: string };
        Relationships: [];
      };
      work_pipeline_stages: {
        Row: { id: string; work_pipeline_id: string; name: string; sort_order: number; created_at: string };
        Insert: { id?: string; work_pipeline_id: string; name: string; sort_order?: number; created_at?: string };
        Update: { id?: string; work_pipeline_id?: string; name?: string; sort_order?: number; created_at?: string };
        Relationships: [];
      };
      work_items: {
        Row: { id: string; work_pipeline_id: string; stage_id: string; deal_id: string; title: string; assigned_to: string | null; request_note: string | null; deadline: string | null; product_category_id: string | null; created_by: string | null; created_at: string; stage_changed_at: string };
        Insert: { id?: string; work_pipeline_id: string; stage_id: string; deal_id: string; title: string; assigned_to?: string | null; request_note?: string | null; deadline?: string | null; product_category_id?: string | null; created_by?: string | null; created_at?: string; stage_changed_at?: string };
        Update: { id?: string; work_pipeline_id?: string; stage_id?: string; deal_id?: string; title?: string; assigned_to?: string | null; request_note?: string | null; deadline?: string | null; product_category_id?: string | null; created_by?: string | null; created_at?: string; stage_changed_at?: string };
        Relationships: [];
      };
      spare_parts: {
        Row: {
          id: string;
          category_id: string;
          name: string;
          price: number;
          notes: string | null;
          created_by: string | null;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          category_id: string;
          name: string;
          price?: number;
          notes?: string | null;
          created_by?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          category_id?: string;
          name?: string;
          price?: number;
          notes?: string | null;
          created_by?: string | null;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [];
      };
      product_maintenance_log: {
        Row: {
          id: string;
          product_id: string;
          kind: string;
          happened_at: string;
          scheduled_for: string | null;
          previous_scheduled_for: string | null;
          reschedule_reason: string | null;
          marked_rescheduled: boolean;
          visit_cost: number | null;
          discount: number | null;
          tax_invoice: boolean | null;
          tax_amount: number | null;
          signature_path: string | null;
          edited_at: string | null;
          edited_by: string | null;
          done_on: string | null;
          note: string | null;
          cost: number | null;
          visit_id: string | null;
          technician_id: string | null;
          marked_done: boolean;
          created_by: string | null;
        };
        Insert: {
          id?: string;
          product_id: string;
          kind: string;
          happened_at?: string;
          scheduled_for?: string | null;
          previous_scheduled_for?: string | null;
          reschedule_reason?: string | null;
          marked_rescheduled?: boolean;
          visit_cost?: number | null;
          discount?: number | null;
          tax_invoice?: boolean | null;
          tax_amount?: number | null;
          signature_path?: string | null;
          edited_at?: string | null;
          edited_by?: string | null;
          done_on?: string | null;
          note?: string | null;
          cost?: number | null;
          visit_id?: string | null;
          technician_id?: string | null;
          marked_done?: boolean;
          created_by?: string | null;
        };
        Update: {
          id?: string;
          product_id?: string;
          kind?: string;
          happened_at?: string;
          scheduled_for?: string | null;
          previous_scheduled_for?: string | null;
          reschedule_reason?: string | null;
          marked_rescheduled?: boolean;
          visit_cost?: number | null;
          discount?: number | null;
          tax_invoice?: boolean | null;
          tax_amount?: number | null;
          signature_path?: string | null;
          edited_at?: string | null;
          edited_by?: string | null;
          done_on?: string | null;
          note?: string | null;
          cost?: number | null;
          visit_id?: string | null;
          technician_id?: string | null;
          marked_done?: boolean;
          created_by?: string | null;
        };
        Relationships: [];
      };
      notification_emails: {
        Row: { id: string; email: string; label: string | null; is_active: boolean; created_at: string };
        Insert: { id?: string; email: string; label?: string | null; is_active?: boolean; created_at?: string };
        Update: { id?: string; email?: string; label?: string | null; is_active?: boolean; created_at?: string };
        Relationships: [];
      };
      app_secrets: {
        Row: { key: string; value: string; updated_at: string; updated_by: string | null };
        Insert: { key: string; value: string; updated_at?: string; updated_by?: string | null };
        Update: { key?: string; value?: string; updated_at?: string; updated_by?: string | null };
        Relationships: [];
      };
      customer_product_stage_dates: {
        Row: { product_id: string; stage_id: string; reached_on: string };
        Insert: { product_id: string; stage_id: string; reached_on: string };
        Update: { product_id?: string; stage_id?: string; reached_on?: string };
        Relationships: [];
      };
      customer_product_items: {
        Row: {
          id: string;
          product_id: string;
          name: string;
          quantity: number;
          unit: string | null;
          sort_order: number;
          created_at: string;
        };
        Insert: {
          id?: string;
          product_id: string;
          name: string;
          quantity?: number;
          contract_id?: string | null;
          unit?: string | null;
          sort_order?: number;
          created_at?: string;
        };
        Update: {
          id?: string;
          product_id?: string;
          name?: string;
          quantity?: number;
          contract_id?: string | null;
          unit?: string | null;
          sort_order?: number;
          created_at?: string;
        };
        Relationships: [];
      };
      notifications: {
        Row: {
          id: string;
          user_id: string;
          type:
            | "deal_assigned"
            | "lead_assigned"
            | "activity_scheduled"
            | "activity_reminder"
            | "deal_unassigned"
            | "deals_unassigned"
            | "visit_pending"
            | "visit_update";
          params: Json;
          is_read: boolean;
          created_at: string;
        };
        Insert: {
          id?: string;
          user_id: string;
          type:
            | "deal_assigned"
            | "lead_assigned"
            | "activity_scheduled"
            | "activity_reminder"
            | "deal_unassigned"
            | "deals_unassigned"
            | "visit_pending"
            | "visit_update";
          params?: Json;
          is_read?: boolean;
          created_at?: string;
        };
        Update: {
          id?: string;
          user_id?: string;
          type?:
            | "deal_assigned"
            | "lead_assigned"
            | "activity_scheduled"
            | "activity_reminder"
            | "deal_unassigned"
            | "deals_unassigned"
            | "visit_pending"
            | "visit_update";
          params?: Json;
          is_read?: boolean;
          created_at?: string;
        };
        Relationships: [];
      };
      automation_rules: {
        Row: {
          reassign_agent_ids: string[];
          reassign_method: string;
          id: string;
          name: string;
          stage_id: string;
          after_hours: number;
          action: "unassign" | "reassign";
          note_condition: "any" | "no_note" | "has_note";
          is_active: boolean;
          created_at: string;
        };
        Insert: {
          reassign_agent_ids?: string[];
          reassign_method?: string;
          id?: string;
          name: string;
          stage_id: string;
          after_hours: number;
          action?: "unassign" | "reassign";
          note_condition?: "any" | "no_note" | "has_note";
          is_active?: boolean;
          created_at?: string;
        };
        Update: {
          reassign_agent_ids?: string[];
          reassign_method?: string;
          id?: string;
          name?: string;
          stage_id?: string;
          after_hours?: number;
          action?: "unassign" | "reassign";
          note_condition?: "any" | "no_note" | "has_note";
          is_active?: boolean;
          created_at?: string;
        };
        Relationships: [];
      };
      product_categories: {
        Row: {
          id: string;
          name: string;
          sort_order: number;
          maintenance_interval_months: number | null;
          warranty_policies: { name: string; text: string }[];
          maintenance_tasks: { every_months: number; title: string; replace: string }[];
          ai_notes: string | null;
          created_at: string;
        };
        Insert: {
          id?: string;
          name: string;
          sort_order?: number;
          maintenance_interval_months?: number | null;
          warranty_policies?: { name: string; text: string }[];
          maintenance_tasks?: { every_months: number; title: string; replace: string }[];
          ai_notes?: string | null;
          created_at?: string;
        };
        Update: {
          id?: string;
          name?: string;
          sort_order?: number;
          maintenance_interval_months?: number | null;
          warranty_policies?: { name: string; text: string }[];
          maintenance_tasks?: { every_months: number; title: string; replace: string }[];
          created_at?: string;
        };
        Relationships: [];
      };
      quotes: {
        Row: {
          id: string;
          deal_id: string;
          customer_id: string | null;
          quote_number: string;
          status: Database["public"]["Enums"]["quote_status"];
          valid_until: string | null;
          subtotal: number;
          tax: number;
          total: number;
          created_by: string;
          created_at: string;
          updated_at: string;
        };
        Insert: {
          id?: string;
          deal_id: string;
          customer_id?: string | null;
          quote_number?: string;
          status?: Database["public"]["Enums"]["quote_status"];
          valid_until?: string | null;
          subtotal?: number;
          tax?: number;
          total?: number;
          created_by?: string;
          created_at?: string;
          updated_at?: string;
        };
        Update: {
          id?: string;
          deal_id?: string;
          customer_id?: string | null;
          quote_number?: string;
          status?: Database["public"]["Enums"]["quote_status"];
          valid_until?: string | null;
          subtotal?: number;
          tax?: number;
          total?: number;
          created_by?: string;
          created_at?: string;
          updated_at?: string;
        };
        Relationships: [
          {
            foreignKeyName: "quotes_deal_id_fkey";
            columns: ["deal_id"];
            isOneToOne: false;
            referencedRelation: "deals";
            referencedColumns: ["id"];
          },
          {
            foreignKeyName: "quotes_customer_id_fkey";
            columns: ["customer_id"];
            isOneToOne: false;
            referencedRelation: "customers";
            referencedColumns: ["id"];
          },
        ];
      };
      quote_items: {
        Row: {
          id: string;
          quote_id: string;
          description: string;
          qty: number;
          unit_price: number;
          sort_order: number;
          line_total: number;
        };
        Insert: {
          id?: string;
          quote_id: string;
          description: string;
          qty?: number;
          unit_price?: number;
          sort_order?: number;
        };
        Update: {
          id?: string;
          quote_id?: string;
          description?: string;
          qty?: number;
          unit_price?: number;
          sort_order?: number;
        };
        Relationships: [
          {
            foreignKeyName: "quote_items_quote_id_fkey";
            columns: ["quote_id"];
            isOneToOne: false;
            referencedRelation: "quotes";
            referencedColumns: ["id"];
          },
        ];
      };
    };
    Views: Record<string, never>;
    Functions: {
      report_spare_parts_used: {
        Args: { p_from: string; p_to: string; p_technician?: string; p_area?: string };
        Returns: {
          used_id: string;
          done_on: string;
          customer_id: string;
          customer_name: string;
          area_name: string | null;
          technician_name: string | null;
          product_name: string;
          part_name: string;
          quantity: number;
          unit_price: number;
          line_total: number;
        }[];
      };
      report_maintenance_rescheduled: {
        Args: { p_from: string; p_to: string; p_agent?: string };
        Returns: {
          done_at: string;
          old_at: string | null;
          new_at: string;
          customer_id: string;
          customer_name: string;
          reason: string | null;
          agent_id: string | null;
          agent_name: string | null;
          products: number;
        }[];
      };
      report_maintenance_done: {
        Args: { p_from: string; p_to: string; p_technician?: string; p_area?: string };
        Returns: {
          visit_key: string;
          done_on: string;
          technician_id: string | null;
          technician_name: string | null;
          customer_id: string;
          customer_name: string;
          area_id: string | null;
          area_name: string | null;
          cost: number;
          products: number;
          contract_codes: string | null;
        }[];
      };
      report_work_order: {
        Args: { p_visit_key: string };
        Returns: unknown;
      };
      report_work_orders: {
        Args: { p_visit_keys: string[] };
        Returns: unknown;
      };
      deals_with_activity: {
        Args: Record<string, never>;
        Returns: string[];
      };
      cs_delete_customers: {
        Args: { p_ids: string[]; p_with_products?: boolean };
        Returns: unknown;
      };
      cs_merge_customers: {
        Args: { p_keep: string; p_merge: string[] };
        Returns: number;
      };
      cs_customer_deal_files: {
        Args: { p_customer_id: string };
        Returns: { id: string; deal_id: string; deal_title: string; file_name: string; storage_path: string; kind: string | null; uploaded_by: string | null; created_at: string }[];
      };
      link_deal_files_to_work_item: {
        Args: { p_work_item_id: string; p_attachment_ids: string[] };
        Returns: number;
      };
      work_board_assignees: {
        Args: { p_pipeline_id: string };
        Returns: { id: string; full_name: string | null; email: string }[];
      };
      move_quote_file_to_work: {
        Args: { p_attachment_id: string };
        Returns: undefined;
      };
      move_work_file_to_quote: {
        Args: { p_attachment_id: string };
        Returns: undefined;
      };
      work_item_contacts: {
        Args: { p_pipeline_id: string };
        Returns: { work_item_id: string; deal_agent_id: string | null; contact_name: string | null; contact_phone: string | null }[];
      };
      cs_assignable_agents: {
        Args: Record<string, never>;
        Returns: { id: string; full_name: string | null; email: string }[];
      };
      set_profiles_team: {
        Args: { p_profile_ids: string[]; p_team_id: string | null };
        Returns: undefined;
      };
      has_permission: {
        Args: { p_module: string; p_action: string };
        Returns: boolean;
      };
      has_any_module_permission: {
        Args: { p_module: string };
        Returns: boolean;
      };
      api_create_lead: {
        Args: {
          p_name: string;
          p_phone: string | null;
          p_phone2: string | null;
          p_email: string | null;
          p_source: string;
          p_notes: string | null;
          p_lead_type: string | null;
          p_company_name: string | null;
          p_assigned_to: string | null;
        };
        Returns: Json;
      };
      phone_digits: {
        Args: { p: string };
        Returns: string | null;
      };
      field_visit_action: {
        Args: { p_visit: string; p_action: string; p_note: string | null };
        Returns: string;
      };
      run_automation_rules: {
        Args: Record<string, never>;
        Returns: number;
      };
      leads_my_team: {
        Args: { p_profile_id: string };
        Returns: boolean;
      };
      crm_convert_lead: {
        Args: { p_lead_id: string; p_pending?: boolean };
        Returns: string;
      };
      complete_deal_activity_with_followup: {
        Args: {
          p_activity_id: string;
          p_content: string;
          p_next_type?: string | null;
          p_next_scheduled_at?: string | null;
        };
        Returns: undefined;
      };
    };
    Enums: {
      lead_status: "new" | "contacted" | "qualified" | "converted" | "lost" | "unqualified";
      lead_type: "individual" | "company";
      lead_source: "external_client" | "facebook" | "instagram" | "meta" | "google" | "website" | "event" | "referral" | "whatsapp" | "api" | "odoo";
      quote_status: "draft" | "sent" | "accepted" | "rejected" | "expired";
    };
    CompositeTypes: Record<string, never>;
  };
};
