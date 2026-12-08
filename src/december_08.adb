with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings; use Ada.Strings;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_08 is

   type PW_Parameters is record
      Seed : Unbounded_String;
      Start : Positive;
      Length : Positive;
   end record; -- PW_Parameters

   procedure Read_Input (PW_Parameter : out PW_Parameters) is

      Input_File : File_Type;
      Text : Unbounded_String;
      Seed_String : constant String := "Seed:";
      Start_String : constant String := "Password start:";
      Length_String : constant String := "Password length:";
      Start_At : Natural;

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_08.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Get_Line (Input_File, Text);
      Start_At := Index (Text, Seed_String);
      if Start_At > 0 then
         Start_At := @ + Seed_String'Length;
         PW_Parameter.Seed :=
           Trim (Unbounded_Slice (Text, Start_At, Length (Text)), Both);
      else
         raise Data_Error with "Expected """ & Seed_String & " and found " &
           To_String (Text);
      end if; -- Start_At > 0
      Get_Line (Input_File, Text);
      Start_At := Index (Text, Start_String);
      if Start_At > 0 then
         Start_At := @ + Start_String'Length;
         PW_Parameter.Start :=
           Positive'Value (Slice (Text, Start_At, Length (Text)));
      else
         raise Data_Error with "Expected """ & Start_String & " and found " &
           To_String (Text);
      end if; -- Start_At > 0
      Get_Line (Input_File, Text);
      Start_At := Index (Text, Length_String);
      if Start_At > 0 then
         Start_At := @ + Length_String'Length;
         PW_Parameter.Length :=
           Positive'Value (Slice (Text, Start_At, Length (Text)));
      else
         raise Data_Error with "Expected """ & Length_String & " and found " &
           To_String (Text);
      end if; -- Start_At > 0
      Close (Input_File);
   end Read_Input;

   function Generate (PW_Parameter : in PW_Parameters) return String is

      function Reverse_Copy (Password : in Unbounded_String;
                           N : in Positive) return String is

         Result : String (1 .. N);

      begin -- Reverse_Copy
         for I in Natural range 0 .. N - 1 loop
            Result (N - I) := Element (Password, N + I);
         end loop; -- I in Natural range 0 .. N - 1
         return Result;
      end Reverse_Copy;

   Password : Unbounded_String := PW_Parameter.Seed;
   N : Positive := 1;

   begin -- Generate
      while Length (Password) < PW_Parameter.Length + PW_Parameter.Start loop
         Password := @ & Reverse_Copy (Password, N);
         N := @ + 1;
      end loop; -- Length (Password) < PW_Parameter.Length + PW_Parameter.Start
      return Slice (Password, PW_Parameter.Start,
                    PW_Parameter.Start + PW_Parameter.Length - 1);
   end Generate;

   PW_Parameter : PW_Parameters;

begin -- December_08
   Read_Input (PW_Parameter);
   Put_Line ("Part One : " & Generate (PW_Parameter));
   Put_CPU_Time;
   Put_Line ("Part Two :");
   Put_CPU_Time;
end December_08;
