with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings; use Ada.Strings;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Numerics.Long_Long_Elementary_Functions;
use Ada.Numerics.Long_Long_Elementary_Functions;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_08 is

   type PW_Parameters is record
      Seed : Unbounded_String;
      Start : Positive;
      Length : Positive;
   end record; -- PW_Parameters

   subtype Positions is Long_Long_Integer range 1 .. Long_Long_Integer'Last;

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

   function Find_Password (Seed : in String;
                           Start : in Positions;
                           PW_Length : in Positive) return String is

      --  Each character appended in step K is a copy of an earlier
      --  character, the step K block occupying positions L (K - 1) + 1 ..
      --  L (K), where L (K) = S + K (K + 1) / 2. Position J within the block
      --  is a copy of position 2K - J. Tracing back until the position lies
      --  within the seed gives the character without building the string.

      S : constant Positions := Seed'Length;

      function L (K : in Long_Long_Integer) return Positions is
        (S + K * (K + 1) / 2);

      function Step_Of (P : in Positions) return Positions is

         --  Smallest K such that L (K) >= P, where P > S

         K : Long_Long_Integer :=
           Long_Long_Integer ((Sqrt (8.0 * Long_Long_Float (P - S) + 1.0)
                              - 1.0) / 2.0);

      begin -- Step_Of
         if K < 1 then
            K := 1;
         end if; -- K < 1
         while L (K) < P loop
            K := @ + 1;
         end loop; -- L (K) < P
         while K > 1 and then L (K - 1) >= P loop
            K := @ - 1;
         end loop; -- K > 1 and then L (K - 1) >= P
         return K;
      end Step_Of;

      function Char_At (Position : in Positions) return Character is

         P : Positions := Position;
         K : Positions;

      begin -- Char_At
         while P > S loop
            K := Step_Of (P);
            P := 2 * K - (P - L (K - 1));
         end loop; -- P > S
         return Seed (Seed'First + Natural (P) - 1);
      end Char_At;

      Result : String (1 .. PW_Length);

   begin -- Find_Password
      for I in Result'Range loop
         Result (I) := Char_At (Start + Positions (I) - 1);
      end loop; -- I in Result'Range
      return Result;
   end Find_Password;

   function Part_Two (PW_Parameter : in PW_Parameters) return String is

      Start_2 : constant Positions :=
        100_000_000_000_000 + Positions (PW_Parameter.Start);

   begin -- Part_Two
      return Find_Password (To_String (PW_Parameter.Seed), Start_2,
                            PW_Parameter.Length);
   end Part_Two;

   PW_Parameter : PW_Parameters;

begin -- December_08
   Read_Input (PW_Parameter);
   Put_Line ("Part One : " & Generate (PW_Parameter));
   Put_CPU_Time;
   Put_Line ("Part Two : " & Part_Two (PW_Parameter));
   Put_CPU_Time;
end December_08;
